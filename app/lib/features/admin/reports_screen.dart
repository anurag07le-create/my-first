import 'package:my_first/core/i18n.dart';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/format.dart';
import '../../core/tokens.dart';
import '../../data/reports_repo.dart';
import '../common/widgets.dart';
import 'report_view_screen.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});
  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  String? _busy;
  DateTime? _from = _today().subtract(const Duration(days: 30));
  DateTime? _to = _today();

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  Future<void> _pick({required bool isFrom}) async {
    final initial = (isFrom ? _from : _to) ?? _today();
    final d = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (d == null) return;
    setState(() {
      if (isFrom) {
        _from = d;
        if (_to != null && _to!.isBefore(d)) _to = d;
      } else {
        _to = d;
        if (_from != null && _from!.isAfter(d)) _from = d;
      }
    });
  }

  Future<void> _share(String key) async {
    setState(() => _busy = key);
    try {
      final repo = ReportsRepo();
      final rows = await repo.rows(key, from: _from, to: _to);
      final csv = repo.toCsv(rows);
      final file = XFile.fromData(
        Uint8List.fromList(utf8.encode(csv)),
        mimeType: 'text/csv',
        name: '$key.csv',
      );
      if (mounted) {
        final n = rows.isEmpty ? 0 : rows.length - 1;
        showSnack(context, '$n row${n == 1 ? '' : 's'} in report');
      }
      await Share.shareXFiles([file], fileNameOverrides: ['$key.csv']);
    } catch (e) {
      if (mounted) showSnack(context, '${tr(context, 'Could not build report')}: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  void _open(ReportInfo r) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ReportViewScreen(key: r.key, title: r.title, from: _from, to: _to),
    ));
  }

  Widget _dateField(String label, DateTime? value, bool isFrom) {
    final theme = Theme.of(context);
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _pick(isFrom: isFrom),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: Gap.sm),
          decoration: BoxDecoration(
            border: Border.all(color: theme.colorScheme.outlineVariant),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(Icons.calendar_today_outlined, size: 18, color: theme.colorScheme.primary),
              const HGap(Gap.sm),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                    Text(value == null ? tr(context, 'Any') : dateOnly(value),
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _rangeCard() {
    final theme = Theme.of(context);
    final hasRange = _from != null || _to != null;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(tr(context, 'Date range'),
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              ),
              TextButton(
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: hasRange ? () => setState(() => _from = _to = null) : null,
                child: Text(tr(context, 'Clear')),
              ),
            ],
          ),
          Row(
            children: [
              _dateField(tr(context, 'From'), _from, true),
              const HGap(Gap.md),
              _dateField(tr(context, 'To'), _to, false),
            ],
          ),
          const VGap(Gap.sm),
          Text(
            tr(context, 'Applies to Payment history and Activity log. Other reports always include everything.'),
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _reportCard(ReportInfo r) {
    final theme = Theme.of(context);
    final busy = _busy == r.key;
    final timed = ReportsRepo.timeBased.contains(r.key);
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.md),
      child: AppCard(
        onTap: () => _open(r),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(r.title,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                ),
                if (timed) Icon(Icons.date_range, size: 18, color: theme.colorScheme.primary),
              ],
            ),
            const VGap(Gap.xs),
            Text(r.desc, style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
            const VGap(Gap.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  tooltip: tr(context, 'Share CSV'),
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  onPressed: _busy != null ? null : () => _share(r.key),
                  icon: busy
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.ios_share),
                ),
                const HGap(Gap.sm),
                FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: () => _open(r),
                  icon: const Icon(Icons.table_chart_outlined),
                  label: Text(tr(context, 'View')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final byKey = {for (final r in ReportsRepo.reports) r.key: r};
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Reports'))),
      body: ListView(
        padding: const EdgeInsets.all(Gap.lg),
        children: [
          _rangeCard(),
          for (final g in ReportsRepo.groups) ...[
            SectionTitle(g.title),
            for (final k in g.keys)
              if (byKey[k] != null) _reportCard(byKey[k]!),
          ],
        ],
      ),
    );
  }
}
