import 'package:my_first/core/i18n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/core/format.dart';
import 'package:my_first/core/tokens.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import 'package:my_first/features/admin/pattern_form_screen.dart';
import 'package:my_first/features/common/widgets.dart';
import 'package:my_first/models/pattern.dart';
import 'package:my_first/providers/providers.dart';

const _depts = <(String, String)>[
  ('cut', 'Cutting'),
  ('stitch', 'Stitching'),
  ('trim', 'Thread trimming'),
  ('iron', 'Ironing & packing'),
];

/// List of rate patterns; add/edit opens [PatternFormScreen].
class PatternsScreen extends ConsumerWidget {
  const PatternsScreen({super.key});

  String _summary(RatePattern p, String garment) {
    final parts = <String>[];
    for (final d in _depts) {
      final r = p.rate(d.$1, garment);
      if (r > 0) parts.add('${d.$2} ${money(r)}');
    }
    return parts.isEmpty ? 'not set' : parts.join(', ');
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, RatePattern p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr(ctx, 'Delete this pattern?')),
        content: Text('"${p.name}" will be removed. Lots already created keep their rates.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr(ctx, 'Cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr(ctx, 'Delete')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(patternsRepo).remove(p.id);
      if (context.mounted) showSnack(context, tr(context, 'Pattern deleted'));
    } catch (e) {
      if (!context.mounted) return;
      if (e is PostgrestException && e.code == '23503') {
        showSnack(context, tr(context, 'In use on a lot — cannot delete.'), error: true);
      } else {
        showSnack(context, '${tr(context, 'Could not delete')}: $e', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final async = ref.watch(patternsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Rate patterns'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => const PatternFormScreen())),
        icon: const Icon(Icons.add),
        label: Text(tr(context, 'Create a pattern')),
      ),
      body: async.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
          message: '${tr(context, 'Could not load patterns.')}\n$e',
          onRetry: () => ref.invalidate(patternsProvider),
        ),
        data: (list) {
          if (list.isEmpty) {
            return EmptyState(
              icon: Icons.tune,
              title: tr(context, 'No patterns yet'),
              subtitle: tr(context, 'A pattern is a saved set of rates. Create one to reuse it on every lot.'),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.md, Gap.lg, 96),
            children: [
              Text(
                tr(context, 'A pattern is a saved set of rates. Pick one when you create a lot. '
                'Changing a pattern later does not change existing lots.'),
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              const VGap(Gap.md),
              for (final p in list) ...[
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.name,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700)),
                      const VGap(Gap.xs),
                      Text('Tops: ${_summary(p, 'top')}',
                          style: TextStyle(color: scheme.onSurfaceVariant)),
                      const VGap(2),
                      Text('Pants: ${_summary(p, 'pant')}',
                          style: TextStyle(color: scheme.onSurfaceVariant)),
                      const VGap(Gap.sm),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton.icon(
                            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                            onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => PatternFormScreen(patternId: p.id))),
                            icon: const Icon(Icons.edit_outlined),
                            label: Text(tr(context, 'Edit')),
                          ),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                                minimumSize: const Size(48, 48),
                                foregroundColor: AppColors.danger),
                            onPressed: () => _delete(context, ref, p),
                            icon: const Icon(Icons.delete_outline),
                            label: Text(tr(context, 'Delete')),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const VGap(Gap.md),
              ],
            ],
          );
        },
      ),
    );
  }
}
