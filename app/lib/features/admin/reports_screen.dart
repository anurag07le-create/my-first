import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/tokens.dart';
import '../../data/reports_repo.dart';
import '../common/widgets.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});
  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  String? _busy;

  Future<void> _share(String key) async {
    setState(() => _busy = key);
    try {
      final repo = ReportsRepo();
      final rows = await repo.rows(key);
      final csv = repo.toCsv(rows);
      final file = XFile.fromData(
        Uint8List.fromList(utf8.encode(csv)),
        mimeType: 'text/csv',
        name: '$key.csv',
      );
      await Share.shareXFiles([file], fileNameOverrides: ['$key.csv']);
    } catch (e) {
      if (mounted) showSnack(context, 'Could not build report: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Reports')),
      body: ListView.separated(
        padding: const EdgeInsets.all(Gap.lg),
        itemCount: ReportsRepo.reports.length,
        separatorBuilder: (_, __) => const VGap(Gap.md),
        itemBuilder: (_, i) {
          final r = ReportsRepo.reports[i];
          final busy = _busy == r.key;
          return AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(r.title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                const VGap(Gap.xs),
                Text(r.desc, style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
                const VGap(Gap.md),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                    onPressed: _busy != null ? null : () => _share(r.key),
                    icon: busy
                        ? const SizedBox(
                            width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.ios_share),
                    label: const Text('Share CSV'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
