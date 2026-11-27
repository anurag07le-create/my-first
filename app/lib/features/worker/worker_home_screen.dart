import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/l10n/app_localizations.dart';
import 'package:my_first/core/i18n.dart';
import '../../core/format.dart';
import '../../core/tokens.dart';
import '../../data/storage_repo.dart';
import '../../models/enums.dart';
import '../../models/lot.dart';
import '../../providers/providers.dart';
import '../common/photo_field.dart';
import '../common/widgets.dart';

/// Stage a role acts on (null = none, e.g. cutting).
int? workerActionStage(AppRole? r) => switch (r) {
      AppRole.stitching => 1,
      AppRole.qc => 2,
      AppRole.trimming => 3,
      AppRole.packing => 4,
      _ => null,
    };

/// Pieces currently at the line for its stage.
int _piecesAt(LotLine x) => switch (x.stage) {
      1 => x.qty,
      2 => x.q2,
      3 => x.q2,
      4 => x.q3,
      _ => x.currentQty,
    };

class _Job {
  final Lot lot;
  final LotLine line;
  final LotGroup? group;
  const _Job(this.lot, this.line, this.group);
  String get label {
    final g = group;
    final what = g == null ? '' : ' · ${g.colour} ${g.type.label}';
    return 'Lot ${lotLabel(lot.lotNo)}$what · ${line.size}';
  }
}

class WorkerHomeScreen extends ConsumerWidget {
  const WorkerHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L.of(context);
    final profile = ref.watch(profileProvider).valueOrNull;
    final role = profile?.role;
    final stage = workerActionStage(role);
    final lotsAsync = ref.watch(lotsProvider);

    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(role?.label ?? l.myWork),
        if ((profile?.fullName ?? '').isNotEmpty)
          Text(profile!.fullName, style: Theme.of(context).textTheme.bodySmall),
      ],
    );

    return Scaffold(
      appBar: AppBar(title: title, toolbarHeight: 64),
      body: lotsAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: '$e', onRetry: () => ref.invalidate(lotsProvider)),
        data: (lots) {
          if (stage == null) return _CuttingView(lots: lots);
          final jobs = <_Job>[];
          for (final lot in lots.where((x) => !x.isClosed)) {
            final lines = ref.watch(lotLinesProvider(lot.id)).valueOrNull ?? const <LotLine>[];
            final groups = ref.watch(lotGroupsProvider(lot.id)).valueOrNull ?? const <LotGroup>[];
            final gm = {for (final g in groups) g.id: g};
            for (final x in lines.where((x) => x.stage == stage)) {
              jobs.add(_Job(lot, x, gm[x.groupId]));
            }
          }
          return ListView(
            padding: const EdgeInsets.all(Gap.lg),
            children: [
              Text('${l.myJobsToday} (${jobs.length})',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const VGap(Gap.md),
              if (jobs.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: Gap.xxl),
                  child: EmptyState(icon: Icons.check_circle_outline, title: l.nothingWaiting),
                )
              else
                for (final j in jobs) ...[
                  _JobCard(job: j, role: role!),
                  const VGap(Gap.md),
                ],
            ],
          );
        },
      ),
    );
  }
}

class _CuttingView extends StatelessWidget {
  final List<Lot> lots;
  const _CuttingView({required this.lots});
  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    if (lots.isEmpty) return EmptyState(icon: Icons.content_cut, title: l.nothingWaiting);
    return ListView(
      padding: const EdgeInsets.all(Gap.lg),
      children: [
        Text('Recent lots', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
        const VGap(Gap.md),
        for (final lot in lots.take(30)) ...[
          AppCard(
            child: Row(
              children: [
                const Icon(Icons.content_cut),
                const HGap(Gap.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Lot ${lotLabel(lot.lotNo)}',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                      Text('Design ${lot.designNo} · ${lot.colours.join(', ')}'),
                    ],
                  ),
                ),
                Text(dateOnly(lot.createdAt)),
              ],
            ),
          ),
          const VGap(Gap.sm),
        ],
      ],
    );
  }
}

class _JobCard extends ConsumerWidget {
  final _Job job;
  final AppRole role;
  const _JobCard({required this.job, required this.role});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L.of(context);
    final pcs = _piecesAt(job.line);
    final isQc = role == AppRole.qc;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(job.label, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const VGap(Gap.xs),
          Text('$pcs ${l.pieces}',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          const VGap(Gap.md),
          if (job.line.isPending)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.hourglass_top, color: AppColors.warning, size: 18),
                const HGap(Gap.sm),
                Flexible(
                  child: Text(tr(context, 'Submitted — waiting for approval'),
                      style: const TextStyle(color: AppColors.warning, fontWeight: FontWeight.w700)),
                ),
              ]),
            )
          else
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton.icon(
                icon: Icon(isQc ? Icons.verified_outlined : Icons.done_all),
                label: Text(isQc ? 'QC approve' : l.markDoneEnterPieces,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                onPressed: () => isQc ? _approve(context, ref) : _enter(context, ref),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _approve(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(lotsRepo).qcApprove(job.line, job.label);
      if (context.mounted) showSnack(context, 'Approved');
    } catch (e) {
      if (context.mounted) showSnack(context, '$e', error: true);
    }
  }

  Future<void> _enter(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(lotsRepo);
    final storage = ref.read(storageRepo);
    final result = await showModalBottomSheet<(int, String?, Uint8List)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ReceiveSheet(max: _piecesAt(job.line), title: job.label),
    );
    if (result == null) return;
    try {
      final path = await storage.upload(
          StorageRepo.lotBucket, result.$3, 'lines/${job.line.id}-${job.line.stage}.jpg');
      await repo.recordReceived(job.line, result.$1, result.$2, job.label, photoPath: path);
      if (context.mounted) showSnack(context, tr(context, 'Submitted for approval'));
    } catch (e) {
      if (context.mounted) showSnack(context, '$e', error: true);
    }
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
  Uint8List? _bytes;

  @override
  void dispose() {
    _qty.dispose();
    _reason.dispose();
    super.dispose();
  }

  void _submit() {
    final l = L.of(context);
    final n = int.tryParse(_qty.text.trim());
    if (n == null || n < 0 || n > widget.max) {
      setState(() => _err = '0 - ${widget.max}');
      return;
    }
    final reason = _reason.text.trim();
    if (n < widget.max && reason.isEmpty) {
      setState(() => _err = l.reasonIfFewer);
      return;
    }
    final photo = _bytes;
    if (photo == null) {
      setState(() => _err = 'Please add a photo of the work.');
      return;
    }
    Navigator.pop(context, (n, n < widget.max ? reason : null, photo));
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final short = (int.tryParse(_qty.text.trim()) ?? widget.max) < widget.max;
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
                labelText: '${l.piecesReceived} (max ${widget.max})',
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() => _err = null),
            ),
            if (short) ...[
              const VGap(Gap.md),
              TextField(
                controller: _reason,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(labelText: l.reasonIfFewer, border: const OutlineInputBorder()),
                onChanged: (_) => setState(() => _err = null),
              ),
            ],
            const VGap(Gap.md),
            PhotoField(
              label: 'Photo of the work',
              required: true,
              onChanged: (b) => setState(() {
                _bytes = b;
                _err = null;
              }),
            ),
            if (_err != null) ...[
              const VGap(Gap.sm),
              Text(_err!, style: const TextStyle(color: AppColors.danger)),
            ],
            const VGap(Gap.lg),
            Row(
              children: [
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
              ],
            ),
          ],
        ),
      ),
    );
  }
}
