import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/core/i18n.dart';
import 'package:my_first/l10n/app_localizations.dart';
import '../../core/format.dart';
import '../../core/tokens.dart';
import '../../data/storage_repo.dart';
import '../../models/lot.dart';
import '../../models/worker.dart';
import '../../providers/providers.dart';
import '../common/supa_image.dart';
import '../common/widgets.dart';
import 'lot_detail_screen.dart';
import 'worker_form_screen.dart';

/// Which stage a line is at for the worker's role on it: stitching=1,
/// trimming=3, packing=4. Null if the worker is not assigned on the line.
int? _roleStage(LotLine x, String workerId) {
  if (x.jobberId == workerId) return 1;
  if (x.trimmerId == workerId) return 3;
  if (x.packerId == workerId) return 4;
  return null;
}

String _roleName(BuildContext c, int roleStage) => switch (roleStage) {
      1 => tr(c, 'Stitching'),
      3 => tr(c, 'Trimming'),
      _ => tr(c, 'Packing'),
    };

/// Pieces waiting with the worker (input of their stage).
int _piecesAt(LotLine x) => switch (x.stage) {
      1 => x.qty,
      2 => x.q2,
      3 => x.q2,
      4 => x.q3,
      _ => x.currentQty,
    };

/// Pieces the worker handed on (output of their stage).
int _piecesDone(LotLine x, int roleStage) => switch (roleStage) {
      1 => x.q2,
      3 => x.q3,
      _ => x.currentQty,
    };

class _Item {
  final Lot lot;
  final LotLine line;
  final int roleStage;
  const _Item(this.lot, this.line, this.roleStage);
}

/// Admin-side worker profile: active work, closed work, receive pieces.
class WorkerDetailScreen extends ConsumerWidget {
  final String workerId;
  const WorkerDetailScreen({super.key, required this.workerId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final worker = ref.watch(workerMapProvider)[workerId];
    final readOnly = ref.watch(profileProvider).valueOrNull?.readOnly == true;
    final linesAsync = ref.watch(workerLinesProvider(workerId));
    final lots = {for (final l in ref.watch(lotsProvider).valueOrNull ?? const <Lot>[]) l.id: l};

    final active = <_Item>[];
    final done = <_Item>[];
    for (final x in linesAsync.valueOrNull ?? const <LotLine>[]) {
      final lot = lots[x.lotId];
      final rs = _roleStage(x, workerId);
      if (lot == null || rs == null) continue;
      final item = _Item(lot, x, rs);
      if (!lot.isClosed && x.stage <= rs) {
        active.add(item);
      } else {
        done.add(item);
      }
    }
    int byLot(_Item a, _Item b) => b.lot.lotNo.compareTo(a.lot.lotNo);
    active.sort(byLot);
    done.sort(byLot);

    return Scaffold(
      appBar: AppBar(
        title: Text(worker?.fullName ?? tr(context, 'Team')),
        actions: [
          IconButton(
            tooltip: tr(context, 'Edit'),
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => WorkerFormScreen(workerId: workerId))),
          ),
        ],
      ),
      body: linesAsync.isLoading && !linesAsync.hasValue
          ? const LoadingView()
          : ListView(
              padding: const EdgeInsets.all(Gap.lg),
              children: [
                if (worker != null) _Header(worker: worker),
                const VGap(Gap.lg),
                _SectionTitle('${tr(context, 'Active work')} (${active.length})'),
                if (active.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: Gap.md),
                    child: Text(tr(context, 'No active work')),
                  ),
                for (final i in active) ...[
                  _WorkCard(item: i, readOnly: readOnly),
                  const VGap(Gap.sm),
                ],
                const VGap(Gap.lg),
                _SectionTitle('${tr(context, 'Closed work')} (${done.length})'),
                if (done.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: Gap.md),
                    child: Text(tr(context, 'No closed work')),
                  ),
                for (final i in done) ...[
                  _WorkCard(item: i, readOnly: true, closed: true),
                  const VGap(Gap.sm),
                ],
              ],
            ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: Gap.sm),
        child: Text(text,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
      );
}

class _Header extends StatelessWidget {
  final Worker worker;
  const _Header({required this.worker});
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      child: Row(children: [
        ClipOval(
          child: SupaImage(
              bucket: StorageRepo.workerBucket, path: worker.photoUrl, width: 52, height: 52, radius: 26),
        ),
        const HGap(Gap.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(worker.fullName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
            if (worker.mobile.isNotEmpty)
              Text(worker.mobile, style: TextStyle(color: scheme.onSurfaceVariant)),
            if (worker.types.isNotEmpty) ...[
              const VGap(Gap.xs),
              Wrap(spacing: Gap.sm, runSpacing: Gap.xs, children: [
                for (final t in worker.types)
                  StatusPill(t.label, fg: scheme.onSecondaryContainer, bg: scheme.secondaryContainer),
              ]),
            ],
          ]),
        ),
      ]),
    );
  }
}

class _WorkCard extends ConsumerWidget {
  final _Item item;
  final bool readOnly;
  final bool closed;
  const _WorkCard({required this.item, required this.readOnly, this.closed = false});

  String _label(LotGroup? g) {
    final what = g == null ? '' : ' · ${g.colour} ${g.type.label}';
    return 'Lot ${lotLabel(item.lot.lotNo)}$what · ${item.line.size}';
  }

  Future<void> _receive(BuildContext context, WidgetRef ref, String label) async {
    final x = item.line;
    final result = await showModalBottomSheet<(int, String?)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ReceiveSheet(max: _piecesAt(x), title: label),
    );
    if (result == null) return;
    try {
      await ref.read(lotsRepo).managerReceive(x, result.$1, result.$2, label);
      ref.invalidate(duesProvider);
      if (context.mounted) showSnack(context, tr(context, 'Received'));
    } catch (e) {
      if (context.mounted) showSnack(context, '$e', error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L.of(context);
    final scheme = Theme.of(context).colorScheme;
    final groups = ref.watch(lotGroupsProvider(item.lot.id)).valueOrNull ?? const <LotGroup>[];
    LotGroup? g;
    for (final x in groups) {
      if (x.id == item.line.groupId) g = x;
    }
    final label = _label(g);
    final x = item.line;
    final canReceive = !closed && !readOnly && x.stage == item.roleStage;
    final pcs = closed ? _piecesDone(x, item.roleStage) : _piecesAt(x);

    return AppCard(
      onTap: () => Navigator.push(
          context, MaterialPageRoute(builder: (_) => LotDetailScreen(lotId: item.lot.id))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          ),
          StatusPill(_roleName(context, item.roleStage),
              fg: scheme.onSecondaryContainer, bg: scheme.secondaryContainer),
        ]),
        const VGap(Gap.xs),
        Text('$pcs ${l.pieces}',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
        if (closed && item.lot.isClosed)
          Text(tr(context, 'Lot closed'), style: TextStyle(color: scheme.onSurfaceVariant))
        else if (!closed && x.stage < item.roleStage)
          Text(tr(context, 'Not at this stage yet'), style: TextStyle(color: scheme.onSurfaceVariant)),
        if (canReceive) ...[
          const VGap(Gap.sm),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              icon: const Icon(Icons.done_all),
              label: Text(tr(context, 'Done — enter pieces')),
              onPressed: () => _receive(context, ref, label),
            ),
          ),
        ],
      ]),
    );
  }
}

class _ReceiveSheet extends StatefulWidget {
  final int max;
  final String title;
  const _ReceiveSheet({required this.max, required this.title});
  @override
  State<_ReceiveSheet> createState() => _ReceiveSheetState();
}

class _ReceiveSheetState extends State<_ReceiveSheet> {
  late final TextEditingController _qty = TextEditingController(text: '${widget.max}');
  final TextEditingController _reason = TextEditingController();
  String? _err;

  @override
  void dispose() {
    _qty.dispose();
    _reason.dispose();
    super.dispose();
  }

  void _submit() {
    final l = L.of(context);
    final n = int.tryParse(_qty.text.trim());
    if (n == null || n < 0) {
      setState(() => _err = l.piecesReceived);
      return;
    }
    final reason = _reason.text.trim();
    if (n != widget.max && reason.isEmpty) {
      setState(() => _err = l.reasonIfFewer);
      return;
    }
    Navigator.pop(context, (n, n != widget.max ? reason : null));
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final differs = (int.tryParse(_qty.text.trim()) ?? widget.max) != widget.max;
    return Padding(
      padding: EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, MediaQuery.of(context).viewInsets.bottom + Gap.lg),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const VGap(Gap.md),
            TextField(
              controller: _qty,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              decoration: InputDecoration(
                labelText: '${l.piecesReceived} (${tr(context, 'expected')} ${widget.max})',
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() => _err = null),
            ),
            if (differs) ...[
              const VGap(Gap.md),
              TextField(
                controller: _reason,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(labelText: l.reasonIfFewer, border: const OutlineInputBorder()),
                onChanged: (_) => setState(() => _err = null),
              ),
            ],
            if (_err != null) ...[
              const VGap(Gap.sm),
              Text(_err!, style: const TextStyle(color: AppColors.danger)),
            ],
            const VGap(Gap.lg),
            Row(children: [
              Expanded(
                child: SizedBox(
                  height: 52,
                  child: OutlinedButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
                ),
              ),
              const HGap(Gap.md),
              Expanded(
                child: SizedBox(
                  height: 52,
                  child: FilledButton(onPressed: _submit, child: Text(l.save)),
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}
