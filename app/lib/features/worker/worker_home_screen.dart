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
import '../common/supa_image.dart';
import '../common/widgets.dart';

/// Stage a role acts on (null = none, e.g. cutting).
int? workerActionStage(AppRole? r) => switch (r) {
      AppRole.stitching => 1,
      AppRole.qc => 2,
      AppRole.trimming => 3,
      AppRole.packing => 4,
      _ => null,
    };

/// All actionable stages for a set of roles (stitch/qc/trim/pack; cutting -> none).
Set<int> workerStages(List<AppRole> roles) =>
    roles.map(workerActionStage).whereType<int>().toSet();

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
    final roles = profile?.roles ?? const <AppRole>[];
    final stages = workerStages(roles);
    final lotsAsync = ref.watch(lotsProvider);

    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(roles.isEmpty ? l.myWork : roles.map((r) => r.label).join(' · ')),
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
          if (stages.isEmpty) {
            return roles.contains(AppRole.cutting)
                ? _CuttingView(lots: lots)
                : EmptyState(icon: Icons.check_circle_outline, title: l.nothingWaiting);
          }
          final jobs = <_Job>[];
          for (final lot in lots.where((x) => !x.isClosed)) {
            final lines = ref.watch(lotLinesProvider(lot.id)).valueOrNull ?? const <LotLine>[];
            final groups = ref.watch(lotGroupsProvider(lot.id)).valueOrNull ?? const <LotGroup>[];
            final gm = {for (final g in groups) g.id: g};
            for (final x in lines.where((x) => stages.contains(x.stage))) {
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
                  _JobCard(job: j),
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
  const _JobCard({required this.job});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L.of(context);
    final pcs = _piecesAt(job.line);
    final isQc = job.line.stage == 2;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (job.lot.photoUrl.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SupaImage(
                  bucket: StorageRepo.lotBucket, path: job.lot.photoUrl, height: 130, width: double.infinity),
            ),
            const VGap(Gap.sm),
          ],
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
                label: Text(isQc ? tr(context, 'Send QC for approval') : l.markDoneEnterPieces,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                onPressed: () => isQc ? _submitQc(context, ref) : _enter(context, ref),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _submitQc(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(lotsRepo);
    try {
      final wid = await repo.ensureMyWorker();
      await repo.recordReceived(job.line, _piecesAt(job.line), null, job.label, workerId: wid);
      if (context.mounted) showSnack(context, tr(context, 'Submitted for approval'));
    } catch (e) {
      if (context.mounted) showSnack(context, '$e', error: true);
    }
  }

  Future<void> _enter(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(lotsRepo);
    final result = await showModalBottomSheet<(int, String?)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ReceiveSheet(max: _piecesAt(job.line), title: job.label),
    );
    if (result == null) return;
    try {
      final wid = await repo.ensureMyWorker();
      await repo.recordReceived(job.line, result.$1, result.$2, job.label, workerId: wid);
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
    Navigator.pop(context, (n, n < widget.max ? reason : null));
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
