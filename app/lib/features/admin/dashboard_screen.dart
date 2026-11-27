import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/core/i18n.dart';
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
      appBar: AppBar(title: Text(tr(context, 'My First'))),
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
                  StatTile(label: tr(context, 'Lots'), value: '${all.length}', icon: Icons.inventory_2_outlined),
                  StatTile(
                    label: tr(context, 'Outstanding'),
                    value: outstanding == null ? '-' : money(outstanding),
                    color: AppColors.warning,
                    icon: Icons.currency_rupee,
                  ),
                  StatTile(
                    label: tr(context, 'People'),
                    value: workers == null ? '-' : '${workers.length}',
                    color: AppColors.info,
                    icon: Icons.groups_outlined,
                  ),
                  StatTile(
                    label: tr(context, 'Patterns'),
                    value: patterns == null ? '-' : '${patterns.length}',
                    color: AppColors.success,
                    icon: Icons.straighten,
                  ),
                ],
              ),
              SectionTitle(tr(context, 'Work in progress')),
              AppCard(child: _WipChart(lotIds: [for (final l in open) l.id])),
              SectionTitle(tr(context, 'Open lots')),
              Text('${open.length} open  ·  $closedCount closed',
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
              const VGap(Gap.md),
              if (open.isEmpty)
                SizedBox(
                    height: 200, child: EmptyState(icon: Icons.check_circle_outline, title: tr(context, 'No open lots')))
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

/// Pieces currently waiting at each stage across all open lots, plus a
/// bottleneck callout.
class _WipChart extends ConsumerWidget {
  final List<String> lotIds;
  const _WipChart({required this.lotIds});

  static const _names = ['Stitching', 'QC', 'Trimming', 'Packing'];
  static const _short = ['Stitch', 'QC', 'Trim', 'Pack'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    // bucket 0: stitching (stage 0-1), 1: QC (2), 2: trimming (3), 3: packing (4)
    final totals = List<int>.filled(4, 0);
    for (final id in lotIds) {
      final lines = ref.watch(lotLinesProvider(id)).valueOrNull;
      if (lines == null) continue;
      for (final l in lines) {
        final s = l.stage;
        if (s < 0 || s > 4) continue;
        final bucket = s <= 1 ? 0 : s - 1;
        totals[bucket] += l.currentQty;
      }
    }

    final maxV = totals.reduce((a, b) => a > b ? a : b);
    if (maxV == 0) {
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            const Icon(Icons.check_circle_outline, color: AppColors.success),
            const HGap(Gap.sm),
            Expanded(
              child: Text(tr(context, 'All caught up - no pieces waiting at any stage.'),
                  style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
            ),
          ],
        ),
      );
    }

    final top = totals.indexOf(maxV);
    final labelStyle = textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 180,
          width: double.infinity,
          child: BarChart(
            BarChartData(
              alignment: BarChartAlignment.spaceAround,
              maxY: maxV * 1.2,
              minY: 0,
              gridData: const FlGridData(show: false),
              borderData: FlBorderData(show: false),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipItem: (group, _, rod, __) => BarTooltipItem(
                    '${tr(context, _names[group.x])}\n${rod.toY.toInt()} ${tr(context, 'pcs')}',
                    TextStyle(color: scheme.onInverseSurface, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              titlesData: FlTitlesData(
                leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 28,
                    getTitlesWidget: (value, meta) {
                      final i = value.toInt();
                      if (i < 0 || i >= _short.length) return const SizedBox.shrink();
                      return SideTitleWidget(
                        axisSide: meta.axisSide,
                        child: Text(tr(context, _short[i]), style: labelStyle),
                      );
                    },
                  ),
                ),
              ),
              barGroups: [
                for (var i = 0; i < 4; i++)
                  BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: totals[i].toDouble(),
                        width: 28,
                        color: AppColors.primary,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const VGap(Gap.sm),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: AppColors.warning),
              const HGap(Gap.sm),
              Expanded(
                child: Text(
                  'Bottleneck: ${_names[top]} has $maxV pieces waiting.',
                  style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ],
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
