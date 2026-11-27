import 'package:my_first/core/i18n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/format.dart';
import '../../core/supabase.dart';
import '../../core/tokens.dart';
import '../common/widgets.dart';

enum _HistFilter { all, payments, lots, money }

class _HistEntry {
  final String event;
  final String? lotId;
  final String? actorId;
  final bool isFin;
  final DateTime? at;
  const _HistEntry(this.event, this.lotId, this.actorId, this.isFin, this.at);

  bool get isPayment {
    final e = event.toLowerCase();
    return e.contains('paid') || e.contains('payment');
  }
}

class _HistData {
  final List<_HistEntry> entries;
  final Map<String, String> lotLabels;
  final Map<String, String> names;
  const _HistData(this.entries, this.lotLabels, this.names);
}

/// Read-only admin audit log built from `activity_log`.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  late Future<_HistData> _future;
  _HistFilter _filter = _HistFilter.all;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_HistData> _load() async {
    final results = await Future.wait([
      sb.from('activity_log').select().order('created_at', ascending: false).limit(500),
      sb.from('lots').select('id,lot_no'),
      sb.from('profiles').select('id,full_name'),
    ]);
    final logs = results[0] as List;
    final lots = results[1] as List;
    final profs = results[2] as List;

    final lotLabels = <String, String>{};
    for (final l in lots) {
      final m = l as Map;
      final no = m['lot_no'];
      final n = no is int ? no : int.tryParse('$no');
      lotLabels['${m['id']}'] = n != null ? 'Lot ${lotLabel(n)}' : 'Lot $no';
    }
    final names = <String, String>{};
    for (final p in profs) {
      final m = p as Map;
      final name = (m['full_name'] ?? '').toString().trim();
      if (name.isNotEmpty) names['${m['id']}'] = name;
    }
    final entries = <_HistEntry>[
      for (final r in logs)
        _HistEntry(
          ((r as Map)['event'] ?? '').toString(),
          r['lot_id']?.toString(),
          r['actor_id']?.toString(),
          r['is_fin'] == true,
          r['created_at'] == null ? null : DateTime.tryParse(r['created_at'].toString()),
        ),
    ];
    return _HistData(entries, lotLabels, names);
  }

  Future<void> _refresh() async {
    final f = _load();
    setState(() => _future = f);
    try {
      await f;
    } catch (_) {}
  }

  bool _matches(_HistEntry e) {
    switch (_filter) {
      case _HistFilter.all:
        return true;
      case _HistFilter.payments:
        return e.isPayment;
      case _HistFilter.lots:
        return e.lotId != null;
      case _HistFilter.money:
        return e.isFin;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'History'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.sm),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<_HistFilter>(
                showSelectedIcon: false,
                style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(0, 48))),
                segments: [
                  ButtonSegment(value: _HistFilter.all, label: Text(tr(context, 'All'))),
                  ButtonSegment(value: _HistFilter.payments, label: Text(tr(context, 'Payments'))),
                  ButtonSegment(value: _HistFilter.lots, label: Text(tr(context, 'Lots'))),
                  ButtonSegment(value: _HistFilter.money, label: Text(tr(context, 'Money'))),
                ],
                selected: {_filter},
                onSelectionChanged: (s) => setState(() => _filter = s.first),
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<_HistData>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) return const LoadingView();
                if (snap.hasError) {
                  return ErrorView(message: '${tr(context, 'Could not load history.')}\n${snap.error}', onRetry: _refresh);
                }
                final data = snap.data!;
                final list = data.entries.where(_matches).toList();
                if (list.isEmpty) {
                  return RefreshIndicator(
                    onRefresh: _refresh,
                    child: LayoutBuilder(
                      builder: (context, c) => ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          SizedBox(
                            height: c.maxHeight,
                            child: EmptyState(icon: Icons.history, title: tr(context, 'No history yet'), subtitle: tr(context, 'Activity will show up here.')),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                return RefreshIndicator(onRefresh: _refresh, child: _timeline(context, list, data));
              },
            ),
          ),
        ],
      ),
    );
  }

  String _dayKey(DateTime? t) => t == null ? tr(context, 'Unknown date') : dateOnly(t);

  Widget _timeline(BuildContext context, List<_HistEntry> list, _HistData data) {
    final scheme = Theme.of(context).colorScheme;
    final children = <Widget>[];
    String? lastDay;
    for (final e in list) {
      final day = _dayKey(e.at);
      if (day != lastDay) {
        lastDay = day;
        children.add(Padding(
          padding: const EdgeInsets.only(top: Gap.md, bottom: Gap.sm),
          child: Text(day,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w700)),
        ));
      }
      children.add(Padding(
        padding: const EdgeInsets.only(bottom: Gap.sm),
        child: _entryCard(context, e, data),
      ));
    }
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.xl),
      children: children,
    );
  }

  Widget _entryCard(BuildContext context, _HistEntry e, _HistData data) {
    final scheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    final isPay = e.isPayment || e.isFin;
    final icon = isPay ? Icons.payments_outlined : (e.lotId != null ? Icons.inventory_2_outlined : Icons.history);
    final color = isPay ? AppColors.success : (e.lotId != null ? AppColors.primary : scheme.outline);
    final lot = e.lotId == null ? null : data.lotLabels[e.lotId];
    final actor = e.actorId == null ? null : data.names[e.actorId];
    final meta = <String>[
      if (lot != null) lot,
      if (actor != null) actor,
      if (e.at != null) dateShort(e.at),
    ].join(' · ');

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: Gap.md),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(Radii.sm)),
              child: Icon(icon, color: color, size: 22),
            ),
            const HGap(Gap.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.event.isEmpty ? tr(context, 'Activity') : e.event,
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                  if (meta.isNotEmpty) ...[
                    const VGap(2),
                    Text(meta, style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
