import 'package:my_first/core/i18n.dart';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/tokens.dart';
import '../../data/reports_repo.dart';
import '../common/widgets.dart';

/// Shows a report as an on-screen, scrollable table with CSV share.
class ReportViewScreen extends ConsumerStatefulWidget {
  /// [key] is the report key (also used as the widget key).
  ReportViewScreen({
    required String key,
    required this.title,
    this.from,
    this.to,
  })  : reportKey = key,
        super(key: ValueKey('report_view_$key'));

  final String reportKey;
  final String title;
  final DateTime? from;
  final DateTime? to;

  @override
  ConsumerState<ReportViewScreen> createState() => _ReportViewScreenState();
}

class _ReportViewScreenState extends ConsumerState<ReportViewScreen> {
  late Future<List<List<String>>> _future;
  List<List<String>>? _rows;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = ReportsRepo()
        .rows(widget.reportKey, from: widget.from, to: widget.to)
        .then((r) {
      _rows = r;
      return r;
    });
  }

  Future<void> _share() async {
    try {
      final rows = _rows ??
          await ReportsRepo().rows(widget.reportKey, from: widget.from, to: widget.to);
      final csv = ReportsRepo().toCsv(rows);
      final name = '${widget.reportKey}.csv';
      final file = XFile.fromData(
        Uint8List.fromList(utf8.encode(csv)),
        mimeType: 'text/csv',
        name: name,
      );
      await Share.shareXFiles([file], fileNameOverrides: [name]);
    } catch (e) {
      if (mounted) showSnack(context, '${tr(context, 'Could not share report')}: $e', error: true);
    }
  }

  Widget _table(List<List<String>> rows) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final header = rows.first;
    final cols = header.length;
    final data = rows.skip(1).toList();

    String cell(List<String> r, int i) => i < r.length ? r[i] : '';

    return SingleChildScrollView(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: WidgetStatePropertyAll(scheme.primary.withOpacity(0.12)),
          headingTextStyle: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w800,
            color: scheme.primary,
          ),
          dataTextStyle: theme.textTheme.bodyMedium,
          headingRowHeight: 48,
          dataRowMinHeight: 48,
          dataRowMaxHeight: 64,
          columnSpacing: 24,
          horizontalMargin: Gap.md,
          dividerThickness: 0.5,
          columns: [
            for (var i = 0; i < cols; i++) DataColumn(label: Text(header[i])),
          ],
          rows: [
            for (var n = 0; n < data.length; n++)
              DataRow(
                color: WidgetStatePropertyAll(
                  n.isOdd ? scheme.surfaceContainerHighest.withOpacity(0.5) : Colors.transparent,
                ),
                cells: [
                  for (var i = 0; i < cols; i++) DataCell(Text(cell(data[n], i))),
                ],
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: tr(context, 'Share CSV'),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: const Icon(Icons.ios_share),
            onPressed: _share,
          ),
        ],
      ),
      body: FutureBuilder<List<List<String>>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const LoadingView();
          if (snap.hasError) {
            return ErrorView(
              message: '${tr(context, 'Could not load report')}: ${snap.error}',
              onRetry: () => setState(_load),
            );
          }
          final rows = snap.data ?? const <List<String>>[];
          if (rows.length <= 1) {
            return EmptyState(
              icon: Icons.table_chart_outlined,
              title: tr(context, 'No data'),
              subtitle: tr(context, 'This report has no rows for the selected range.'),
            );
          }
          final n = rows.length - 1;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.sm),
                child: Text(
                  '$n row${n == 1 ? '' : 's'}',
                  style: theme.textTheme.labelMedium
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ),
              Expanded(child: _table(rows)),
            ],
          );
        },
      ),
    );
  }
}
