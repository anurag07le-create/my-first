import 'package:my_first/core/i18n.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/supabase.dart';
import '../../core/tokens.dart';
import '../common/widgets.dart';

/// Admin analytics: charts + plain-English insights computed client-side.
class AnalyticsScreen extends ConsumerStatefulWidget {
  const AnalyticsScreen({super.key});
  @override
  ConsumerState<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _Data {
  final List<Map<String, dynamic>> lots;
  final List<Map<String, dynamic>> lines;
  final List<Map<String, dynamic>> workers;
  final List<Map<String, dynamic>> payments;
  _Data(this.lots, this.lines, this.workers, this.payments);
}

class _AnalyticsScreenState extends ConsumerState<AnalyticsScreen> {
  late Future<_Data> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Map<String, dynamic>>> _rows(Future<dynamic> q) async =>
      ((await q) as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();

  Future<_Data> _load() async {
    final r = await Future.wait([
      _rows(sb.from('lots').select('id,lot_no,closed_at,created_at')),
      _rows(sb.from('lot_lines').select(
          'lot_id,stage,qty,recv_stitch,recv_trim,recv_iron,jobber_id,trimmer_id,packer_id,ts')),
      _rows(sb.from('workers').select('id,full_name')),
      _rows(sb.from('payments').select('worker_id,amount,paid_at')),
    ]);
    return _Data(r[0], r[1], r[2], r[3]);
  }

  // ---- helpers ----
  static DateTime? _dt(dynamic v) => v == null ? null : DateTime.tryParse(v.toString())?.toLocal();
  static int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
  static double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Index 0..13 (13 = today) or -1 when outside the 14-day window.
  static int _bucket(DateTime? t, DateTime today) {
    if (t == null) return -1;
    final diff = today.difference(_day(t)).inHours ~/ 24;
    if (diff < 0 || diff > 13) return -1;
    return 13 - diff;
  }

  static DateTime? _tsAt(Map<String, dynamic> line, String key) {
    final ts = line['ts'];
    if (ts is Map) return _dt(ts[key]);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Analytics'))),
      body: FutureBuilder<_Data>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const LoadingView();
          if (snap.hasError) {
            return ErrorView(
              message: '${tr(context, 'Could not load analytics.')}\n${snap.error}',
              onRetry: () => setState(() => _future = _load()),
            );
          }
          final data = snap.data!;
          if (data.lots.isEmpty && data.lines.isEmpty && data.payments.isEmpty) {
            return EmptyState(
              icon: Icons.insights_outlined,
              title: tr(context, 'No data yet'),
              subtitle: tr(context, 'Analytics will appear once lots and work are recorded.'),
            );
          }
          return _body(context, data);
        },
      ),
    );
  }

  Widget _body(BuildContext context, _Data data) {
    final now = DateTime.now();
    final today = _day(now);
    final weekAgo = now.subtract(const Duration(days: 7));

    final names = <String, String>{
      for (final w in data.workers) '${w['id']}': (w['full_name'] ?? 'Worker').toString(),
    };
    final openLotIds = <String>{};
    int open = 0, closed = 0, lotsClosedWeek = 0;
    for (final l in data.lots) {
      final c = _dt(l['closed_at']);
      if (c == null) {
        open++;
        openLotIds.add('${l['id']}');
      } else {
        closed++;
        if (c.isAfter(weekAgo)) lotsClosedWeek++;
      }
    }

    final packedPerDay = List<double>.filled(14, 0);
    final paidPerDay = List<double>.filled(14, 0);
    int packedWeek = 0;
    double paidWeek = 0;
    final waiting = List<double>.filled(4, 0); // Stitch, QC, Trim, Pack
    final handled = <String, int>{};
    int shortage = 0, given = 0;

    for (final ln in data.lines) {
      final stage = _i(ln['stage']);
      final qty = _i(ln['qty']);
      final q2 = ln['recv_stitch'] == null ? qty : _i(ln['recv_stitch']);
      final q3 = ln['recv_trim'] == null ? q2 : _i(ln['recv_trim']);
      final q4 = ln['recv_iron'] == null ? q3 : _i(ln['recv_iron']);

      if (stage >= 5) {
        final t = _tsAt(ln, '5');
        if (t != null) {
          if (t.isAfter(weekAgo)) packedWeek += q4;
          final b = _bucket(t, today);
          if (b >= 0) packedPerDay[b] += q4;
        }
      }

      void add(dynamic id, int n) {
        if (id == null) return;
        handled['$id'] = (handled['$id'] ?? 0) + n;
      }

      if (stage >= 2) {
        add(ln['jobber_id'], q2);
        given += qty;
        if (qty > q2) shortage += qty - q2;
      }
      if (stage >= 4) {
        add(ln['trimmer_id'], q3);
        given += q2;
        if (q2 > q3) shortage += q2 - q3;
      }
      if (stage >= 5) {
        add(ln['packer_id'], q4);
        given += q3;
        if (q3 > q4) shortage += q3 - q4;
      }

      if (openLotIds.contains('${ln['lot_id']}') && stage < 5) {
        if (stage <= 1) {
          waiting[0] += qty;
        } else if (stage == 2) {
          waiting[1] += q2;
        } else if (stage == 3) {
          waiting[2] += q3;
        } else {
          waiting[3] += q4;
        }
      }
    }

    for (final p in data.payments) {
      final t = _dt(p['paid_at']);
      final amt = _d(p['amount']);
      if (t == null) continue;
      if (t.isAfter(weekAgo)) paidWeek += amt;
      final b = _bucket(t, today);
      if (b >= 0) paidPerDay[b] += amt;
    }

    final ranked = handled.entries.where((e) => e.value > 0).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final top = ranked.take(5).toList();

    final scheme = Theme.of(context).colorScheme;
    final labelStyle = TextStyle(color: scheme.onSurfaceVariant, fontSize: 10);

    final dayLabels = [for (var i = 0; i < 14; i++) today.subtract(Duration(days: 13 - i))];
    Widget dayTitle(double v, TitleMeta meta) {
      final i = v.toInt();
      if (i < 0 || i > 13 || i % 3 != 1) return const SizedBox.shrink();
      final d = dayLabels[i];
      return SideTitleWidget(axisSide: meta.axisSide, child: Text('${d.day}/${d.month}', style: labelStyle));
    }

    FlTitlesData titles(Widget Function(double, TitleMeta) bottom, {double reserved = 28}) => FlTitlesData(
          show: true,
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 38,
              getTitlesWidget: (v, meta) {
                if (v == meta.max || v == meta.min && v != 0) return const SizedBox.shrink();
                return SideTitleWidget(axisSide: meta.axisSide, child: Text(_short(v), style: labelStyle));
              },
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(showTitles: true, reservedSize: reserved, getTitlesWidget: bottom),
          ),
        );

    final grid = FlGridData(
      show: true,
      drawVerticalLine: false,
      getDrawingHorizontalLine: (_) => FlLine(color: scheme.outlineVariant.withValues(alpha: 0.5), strokeWidth: 1),
    );

    Widget chartBox(Widget chart) => SizedBox(height: 180, width: double.infinity, child: chart);

    Widget empty(String t) => SizedBox(
          height: 80,
          child: Center(child: Text(t, style: TextStyle(color: scheme.onSurfaceVariant))),
        );

    final hasOutput = packedPerDay.any((v) => v > 0);
    final hasPay = paidPerDay.any((v) => v > 0);
    final hasWaiting = waiting.any((v) => v > 0);

    // ---- insights ----
    final insights = <String>[];
    if (hasWaiting) {
      var mi = 0;
      for (var i = 1; i < 4; i++) {
        if (waiting[i] > waiting[mi]) mi = i;
      }
      const sn = ['Stitching', 'QC', 'Trimming', 'Packing'];
      insights.add('Bottleneck: ${sn[mi]} has the most work waiting (${waiting[mi].toInt()} pieces in open lots).');
    }
    if (top.isNotEmpty) {
      insights.add(
          'Top performer: ${names[top.first.key] ?? 'Worker'} has handled ${top.first.value} pieces across all stages.');
    }
    if (given > 0) {
      final rate = shortage / given * 100;
      insights.add('Overall shortage rate is ${rate.toStringAsFixed(1)}% ($shortage of $given pieces handed over came up short).');
    }
    if (packedWeek > 0 || paidWeek > 0) {
      insights.add('This week: $packedWeek pieces packed and ${money(paidWeek)} paid out.');
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.xxl),
      children: [
        SectionTitle(tr(context, 'This week')),
        Row(
          children: [
            Expanded(child: StatTile(label: tr(context, 'Pieces packed'), value: '$packedWeek', color: AppColors.primary, icon: Icons.inventory_2_outlined)),
            const HGap(Gap.sm),
            Expanded(child: StatTile(label: tr(context, 'Paid'), value: money(paidWeek), color: AppColors.mint, icon: Icons.payments_outlined)),
            const HGap(Gap.sm),
            Expanded(child: StatTile(label: tr(context, 'Lots closed'), value: '$lotsClosedWeek', color: AppColors.warning, icon: Icons.task_alt)),
          ],
        ),
        SectionTitle(tr(context, 'Output - last 14 days')),
        AppCard(
          child: !hasOutput
              ? empty(tr(context, 'No pieces packed in the last 14 days'))
              : chartBox(BarChart(BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  minY: 0,
                  gridData: grid,
                  borderData: FlBorderData(show: false),
                  titlesData: titles(dayTitle),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipItem: (g, gi, r, ri) => BarTooltipItem(
                        '${dayLabels[g.x].day}/${dayLabels[g.x].month}\n${r.toY.toInt()} pcs',
                        const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
                      ),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < 14; i++)
                      BarChartGroupData(x: i, barRods: [
                        BarChartRodData(
                          toY: packedPerDay[i],
                          color: AppColors.primary,
                          width: 10,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                        ),
                      ]),
                  ],
                ))),
        ),
        SectionTitle(tr(context, 'Payments - last 14 days')),
        AppCard(
          child: !hasPay
              ? empty(tr(context, 'No payments in the last 14 days'))
              : chartBox(LineChart(LineChartData(
                  minY: 0,
                  minX: 0,
                  maxX: 13,
                  gridData: grid,
                  borderData: FlBorderData(show: false),
                  titlesData: titles(dayTitle),
                  lineTouchData: LineTouchData(
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipItems: (spots) => [
                        for (final s in spots)
                          LineTooltipItem(
                            '${dayLabels[s.x.toInt()].day}/${dayLabels[s.x.toInt()].month}\n${money(s.y)}',
                            const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
                          ),
                      ],
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: [for (var i = 0; i < 14; i++) FlSpot(i.toDouble(), paidPerDay[i])],
                      isCurved: true,
                      curveSmoothness: 0.2,
                      preventCurveOverShooting: true,
                      color: AppColors.mint,
                      barWidth: 3,
                      dotData: const FlDotData(show: false),
                      belowBarData: BarAreaData(show: true, color: AppColors.mint.withValues(alpha: 0.15)),
                    ),
                  ],
                ))),
        ),
        SectionTitle(tr(context, 'Top workers')),
        AppCard(
          child: top.isEmpty
              ? empty(tr(context, 'No worker activity yet'))
              : Column(
                  children: [
                    for (var i = 0; i < top.length; i++)
                      Padding(
                        padding: EdgeInsets.only(top: i == 0 ? 0 : Gap.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text('${i + 1}. ${names[top[i].key] ?? 'Worker'}',
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontWeight: FontWeight.w600)),
                                ),
                                Text('${top[i].value} pcs', style: TextStyle(color: scheme.onSurfaceVariant)),
                              ],
                            ),
                            const VGap(Gap.xs),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(Radii.pill),
                              child: LinearProgressIndicator(
                                value: top.first.value == 0 ? 0 : top[i].value / top.first.value,
                                minHeight: 8,
                                color: AppColors.primary,
                                backgroundColor: scheme.surfaceContainerHighest,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
        SectionTitle(tr(context, 'Lots')),
        AppCard(
          child: (open + closed) == 0
              ? empty(tr(context, 'No lots yet'))
              : chartBox(Row(
                  children: [
                    Expanded(
                      child: PieChart(PieChartData(
                        sectionsSpace: 2,
                        centerSpaceRadius: 36,
                        sections: [
                          if (open > 0)
                            PieChartSectionData(
                              value: open.toDouble(),
                              color: AppColors.primary,
                              radius: 38,
                              title: '$open',
                              titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                            ),
                          if (closed > 0)
                            PieChartSectionData(
                              value: closed.toDouble(),
                              color: AppColors.mint,
                              radius: 38,
                              title: '$closed',
                              titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                            ),
                        ],
                      )),
                    ),
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _legend(AppColors.primary, '${tr(context, 'Open')} ($open)', scheme),
                        const VGap(Gap.sm),
                        _legend(AppColors.mint, '${tr(context, 'Closed')} ($closed)', scheme),
                      ],
                    ),
                    const HGap(Gap.md),
                  ],
                )),
        ),
        SectionTitle(tr(context, 'Work waiting by stage')),
        AppCard(
          child: !hasWaiting
              ? empty(tr(context, 'Nothing waiting in open lots'))
              : chartBox(BarChart(BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  minY: 0,
                  gridData: grid,
                  borderData: FlBorderData(show: false),
                  titlesData: titles((v, meta) {
                    const l = ['Stitch', 'QC', 'Trim', 'Pack'];
                    final i = v.toInt();
                    if (i < 0 || i > 3) return const SizedBox.shrink();
                    return SideTitleWidget(axisSide: meta.axisSide, child: Text(tr(context, l[i]), style: labelStyle.copyWith(fontSize: 11)));
                  }),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipItem: (g, gi, r, ri) => BarTooltipItem(
                        '${r.toY.toInt()} pcs',
                        const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
                      ),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < 4; i++)
                      BarChartGroupData(x: i, barRods: [
                        BarChartRodData(
                          toY: waiting[i],
                          color: const [AppColors.primary, AppColors.info, AppColors.warning, AppColors.mint][i],
                          width: 28,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                        ),
                      ]),
                  ],
                ))),
        ),
        SectionTitle(tr(context, 'Analysis')),
        AppCard(
          child: insights.isEmpty
              ? empty(tr(context, 'Not enough data for insights yet'))
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < insights.length; i++)
                      Padding(
                        padding: EdgeInsets.only(top: i == 0 ? 0 : Gap.sm),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 6, right: Gap.sm),
                              child: Icon(Icons.circle, size: 7, color: AppColors.primary),
                            ),
                            Expanded(child: Text(insights[i], style: Theme.of(context).textTheme.bodyMedium)),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _legend(Color c, String t, ColorScheme scheme) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 12, height: 12, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3))),
          const HGap(Gap.sm),
          Text(t, style: TextStyle(color: scheme.onSurface)),
        ],
      );

  static String _short(double v) {
    if (v >= 100000) return '${(v / 100000).toStringAsFixed(1)}L';
    if (v >= 1000) return '${(v / 1000).toStringAsFixed(v >= 10000 ? 0 : 1)}k';
    return v.toStringAsFixed(0);
  }
}
