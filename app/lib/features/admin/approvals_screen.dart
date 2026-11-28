import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/core/i18n.dart';
import '../../core/tokens.dart';
import '../../data/storage_repo.dart';
import '../../models/lot.dart';
import '../../providers/providers.dart';
import '../common/supa_image.dart';
import '../common/widgets.dart';

/// Admin queue of worker submissions waiting to be approved. Approving a line
/// counts the pieces and advances it to the next stage; rejecting clears it.
class ApprovalsScreen extends ConsumerWidget {
  const ApprovalsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(pendingLinesProvider);
    final lots = {for (final l in ref.watch(lotsProvider).valueOrNull ?? const <Lot>[]) l.id: l};
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Pending approvals'))),
      body: async.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: '$e', onRetry: () => ref.invalidate(pendingLinesProvider)),
        data: (lines) {
          if (lines.isEmpty) {
            return EmptyState(icon: Icons.check_circle_outline, title: tr(context, 'No submissions waiting'));
          }
          return ListView(
            padding: const EdgeInsets.all(Gap.lg),
            children: [
              for (final x in lines) ...[
                _PendingCard(line: x, lot: lots[x.lotId]),
                const VGap(Gap.md),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _PendingCard extends ConsumerWidget {
  final LotLine line;
  final Lot? lot;
  const _PendingCard({required this.line, required this.lot});

  String? _workerId() => switch (line.stage) {
        1 => line.jobberId,
        3 => line.trimmerId,
        _ => line.packerId,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final wid = _workerId();
    final who = wid == null ? '' : (ref.watch(workerMapProvider)[wid]?.fullName ?? '');
    final title = lot != null ? 'Lot ${lot!.lotNo} · ${line.size}' : line.size;
    final reason = (line.pendingReason ?? '').isNotEmpty ? line.pendingReason! : null;
    final repo = ref.read(lotsRepo);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Text(title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            ),
            StageChip(line.stage),
          ]),
          if (who.isNotEmpty) ...[
            const VGap(2),
            Text(who, style: TextStyle(color: scheme.onSurfaceVariant)),
          ],
          const VGap(Gap.sm),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (line.pendingPhoto != null)
              Padding(
                padding: const EdgeInsets.only(right: Gap.md),
                child: SupaImage(bucket: StorageRepo.lotBucket, path: line.pendingPhoto!, width: 64, height: 64),
              ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${line.pendingQty} ${tr(context, 'pcs')}',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                if (reason != null) ...[
                  const VGap(2),
                  Text('${tr(context, 'Reason')}: $reason', style: const TextStyle(color: AppColors.warning)),
                ],
              ]),
            ),
          ]),
          const VGap(Gap.md),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(48, 48))),
                onPressed: () =>
                    _act(context, ref, () => repo.approvePending(line, title), tr(context, 'Submission approved')),
                icon: const Icon(Icons.check),
                label: Text(tr(context, 'Approve')),
              ),
            ),
            const HGap(Gap.sm),
            Expanded(
              child: OutlinedButton.icon(
                style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(48, 48))),
                onPressed: () =>
                    _act(context, ref, () => repo.rejectPending(line, title), tr(context, 'Submission rejected')),
                icon: const Icon(Icons.close),
                label: Text(tr(context, 'Reject')),
              ),
            ),
          ]),
        ],
      ),
    );
  }

  Future<void> _act(BuildContext context, WidgetRef ref, Future<void> Function() fn, String ok) async {
    try {
      await fn();
      ref.invalidate(duesProvider);
      if (context.mounted) showSnack(context, ok);
    } catch (e) {
      if (context.mounted) showSnack(context, '$e', error: true);
    }
  }
}
