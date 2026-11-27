import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/core/format.dart';
import 'package:my_first/core/tokens.dart';
import 'package:my_first/features/common/widgets.dart';
import 'package:my_first/providers/providers.dart';

import 'lot_detail_screen.dart';

/// Admin landing: headline counts and open lots still in progress.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lots = ref.watch(lotsProvider);
    final workers = ref.watch(workersProvider).valueOrNull;
    final patterns = ref.watch(patternsProvider).valueOrNull;
    final dues = ref.watch(duesProvider).valueOrNull;

    final outstanding = dues == null ? null : dues.fold<num>(0, (a, b) => a + b.due);

    return Scaffold(
      appBar: AppBar(title: const Text('My First')),
      body: lots.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
          message: 'Could not load lots.\n$e',
          onRetry: () => ref.invalidate(lotsProvider),
        ),
        data: (all) {
          final open = all.where((l) => !l.isClosed).toList()
            ..sort((a, b) => b.lotNo.compareTo(a.lotNo));
          final closedCount = all.length - open.length;
          return ListView(
            padding: const EdgeInsets.all(Gap.lg),
            children: [
              GridView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  mainAxisExtent: 118,
                ),
                children: [
                  StatTile(label: 'Lots', value: '${all.length}', icon: Icons.inventory_2_outlined),
                  StatTile(
                    label: 'Outstanding',
                    value: outstanding == null ? '-' : money(outstanding),
                    color: AppColors.warning,
                    icon: Icons.currency_rupee,
                  ),
                  StatTile(
                    label: 'People',
                    value: workers == null ? '-' : '${workers.length}',
                    color: AppColors.info,
                    icon: Icons.groups_outlined,
                  ),
                  StatTile(
                    label: 'Patterns',
                    value: patterns == null ? '-' : '${patterns.length}',
                    color: AppColors.success,
                    icon: Icons.straighten,
                  ),
                ],
              ),
              const SectionTitle('Work in progress'),
              Text('${open.length} open  ·  $closedCount closed',
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
              const VGap(Gap.md),
              if (open.isEmpty)
                const SizedBox(
                    height: 200, child: EmptyState(icon: Icons.check_circle_outline, title: 'No open lots'))
              else
                for (final l in open.take(15))
                  Padding(
                    padding: const EdgeInsets.only(bottom: Gap.sm),
                    child: _LotProgressCard(lotId: l.id, lotNo: l.lotNo, design: l.designNo),
                  ),
            ],
          );
        },
      ),
    );
  }
}

class _LotProgressCard extends ConsumerWidget {
  final String lotId;
  final int lotNo;
  final String design;
  const _LotProgressCard({required this.lotId, required this.lotNo, required this.design});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lines = ref.watch(lotLinesProvider(lotId)).valueOrNull;
    final total = lines?.fold<int>(0, (a, b) => a + b.qty) ?? 0;
    final done = lines?.where((l) => l.stage >= 5).fold<int>(0, (a, b) => a + b.qty) ?? 0;
    final waiting = lines?.where((l) => l.stage < 5).toList() ?? const [];
    final minStage =
        waiting.isEmpty ? 5 : waiting.map((l) => l.stage).reduce((a, b) => a < b ? a : b);

    return AppCard(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => LotDetailScreen(lotId: lotId)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Lot ${lotLabel(lotNo)}${design.isEmpty ? '' : '  ·  $design'}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                if (lines != null && waiting.isNotEmpty) StageChip(minStage),
                if (lines != null && waiting.isEmpty)
                  const Icon(Icons.check_circle, color: AppColors.success),
              ],
            ),
            if (lines != null && total > 0) ...[
              const VGap(Gap.sm),
              LinearProgressIndicator(value: done / total, minHeight: 6),
              const VGap(Gap.xs),
              Text('$done of $total pieces packed', style: Theme.of(context).textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}
