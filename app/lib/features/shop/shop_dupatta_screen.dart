import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/core/i18n.dart';
import '../../core/tokens.dart';
import '../../models/dupatta.dart';
import '../../providers/providers.dart';
import '../common/widgets.dart';

/// Dupatta section (under the Shop): raw dupatta stock + inventory. Dupattas are
/// counted in pieces. (Dying challans + attaching to a shop challan come next.)
class ShopDupattaScreen extends ConsumerWidget {
  const ShopDupattaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(dupattaStockProvider);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Dupatta'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context, ref),
        icon: const Icon(Icons.add),
        label: Text(tr(context, 'Add dupatta stock')),
      ),
      body: async.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: '$e', onRetry: () => ref.invalidate(dupattaStockProvider)),
        data: (list) {
          final total = list.fold<int>(0, (a, b) => a + b.pieces);
          return ListView(
            padding: const EdgeInsets.all(Gap.lg),
            children: [
              AppCard(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(tr(context, 'Total dupatta stock'),
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text('$total ${tr(context, 'pcs')}',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 18, color: scheme.primary)),
                  ],
                ),
              ),
              const VGap(Gap.md),
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(Gap.xl),
                  child: Text(tr(context, 'No dupatta stock yet. Tap “Add dupatta stock”.'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: scheme.onSurfaceVariant)),
                )
              else
                for (final s in list) _tile(context, ref, s),
            ],
          );
        },
      ),
    );
  }

  Widget _tile(BuildContext context, WidgetRef ref, DupattaStock s) {
    final scheme = Theme.of(context).colorScheme;
    final title = [
      if (s.designNo.isNotEmpty) '${tr(context, 'Design')} ${s.designNo}',
      if (s.colour.isNotEmpty) s.colour,
    ].join('  ·  ');
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.sm),
      child: AppCard(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title.isEmpty ? tr(context, 'Dupatta') : title,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  if (s.note != null && s.note!.isNotEmpty)
                    Text(s.note!, style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12)),
                ],
              ),
            ),
            Text('${s.pieces} ${tr(context, 'pcs')}',
                style: const TextStyle(fontWeight: FontWeight.w800)),
            IconButton(
              tooltip: tr(context, 'Delete'),
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.danger),
              onPressed: () => _delete(context, ref, s),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final design = TextEditingController();
    final colour = TextEditingController();
    final pcs = TextEditingController();
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(tr(d, 'Add dupatta stock')),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                controller: design,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(labelText: tr(d, 'Design number (optional)'))),
            const VGap(Gap.sm),
            TextField(
                controller: colour,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: tr(d, 'Colour (optional)'))),
            const VGap(Gap.sm),
            TextField(
              controller: pcs,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(labelText: tr(d, 'Pieces')),
            ),
            const VGap(Gap.sm),
            TextField(controller: note, decoration: InputDecoration(labelText: tr(d, 'Note (optional)'))),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr(d, 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(tr(d, 'Add'))),
        ],
      ),
    );
    if (ok != true) return;
    final n = int.tryParse(pcs.text.trim()) ?? 0;
    if (n <= 0) {
      if (context.mounted) showSnack(context, tr(context, 'Enter the number of pieces.'), error: true);
      return;
    }
    try {
      await ref.read(dupattaRepo).addStock(
            designNo: design.text.trim(),
            colour: colour.text.trim(),
            pieces: n,
            note: note.text.trim().isEmpty ? null : note.text.trim(),
          );
      if (context.mounted) showSnack(context, tr(context, 'Dupatta stock added'));
    } catch (e) {
      if (context.mounted) showSnack(context, '${tr(context, 'Could not save')}: $e', error: true);
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, DupattaStock s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(tr(d, 'Delete this dupatta stock?')),
        content: Text('${s.pieces} ${tr(d, 'pcs')}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr(d, 'Cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(d, true),
            child: Text(tr(d, 'Delete')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(dupattaRepo).deleteStock(s.id);
      if (context.mounted) showSnack(context, tr(context, 'Deleted'));
    } catch (e) {
      if (context.mounted) showSnack(context, '${tr(context, 'Could not delete')}: $e', error: true);
    }
  }
}
