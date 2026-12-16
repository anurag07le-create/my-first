import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/core/i18n.dart';
import '../../core/format.dart';
import '../../core/tokens.dart';
import '../../models/lot.dart';
import '../../providers/providers.dart';
import '../common/supa_image.dart';
import '../common/widgets.dart';

/// Inbox for the Sample approver: every lot whose sample is still pending, with
/// the uploaded photo and Approve / Disapprove (with remarks). No money shown.
class SampleApprovalsScreen extends ConsumerWidget {
  const SampleApprovalsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lots = ref.watch(lotsProvider).valueOrNull ?? const <Lot>[];
    final pending = lots.where((l) => l.sampleRequired && l.sampleStatus != 'approved').toList()
      ..sort((a, b) => b.lotNo.compareTo(a.lotNo));
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Sample approvals'))),
      body: pending.isEmpty
          ? EmptyState(
              icon: Icons.check_circle_outline,
              title: tr(context, 'No samples waiting'),
              subtitle: tr(context, 'Lots needing a sample show here until you approve them.'),
            )
          : ListView(
              padding: const EdgeInsets.all(Gap.lg),
              children: [for (final l in pending) _card(context, ref, l), const VGap(80)],
            ),
    );
  }

  Widget _card(BuildContext context, WidgetRef ref, Lot lot) {
    final scheme = Theme.of(context).colorScheme;
    final hasPhoto = (lot.samplePhotoUrl ?? '').isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.md),
      child: AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${tr(context, 'Lot')} ${lot.lotNo}${lot.designNo.isEmpty ? '' : ' · ${lot.designNo}'}',
              style: const TextStyle(fontWeight: FontWeight.w800)),
          if (lot.colours.isNotEmpty)
            Text(lot.colours.join(', '), style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13)),
          if ((lot.sampleNote ?? '').isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('${tr(context, 'Sent back')}: ${lot.sampleNote}',
                  style: const TextStyle(color: AppColors.danger, fontSize: 13, fontWeight: FontWeight.w600)),
            ),
          const VGap(Gap.sm),
          if (hasPhoto) ...[
            SupaImage(bucket: 'lot-photos', path: lot.samplePhotoUrl!, width: double.infinity, height: 180, radius: 10),
            const VGap(Gap.sm),
            Row(children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _approve(context, ref, lot.id),
                  icon: const Icon(Icons.check, size: 18),
                  label: Text(tr(context, 'Approve')),
                ),
              ),
              const HGap(Gap.sm),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _disapprove(context, ref, lot.id),
                  icon: const Icon(Icons.close, size: 18),
                  label: Text(tr(context, 'Disapprove')),
                ),
              ),
            ]),
          ] else
            Row(children: [
              const Icon(Icons.hourglass_empty, size: 18, color: AppColors.warning),
              const HGap(Gap.sm),
              Expanded(child: Text(tr(context, 'Waiting for the cutting sample photo.'),
                  style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13))),
            ]),
        ]),
      ),
    );
  }

  Future<void> _approve(BuildContext context, WidgetRef ref, String lotId) async {
    try {
      await ref.read(lotsRepo).approveSample(lotId);
      if (context.mounted) showSnack(context, tr(context, 'Sample approved'));
    } catch (e) {
      if (context.mounted) showSnack(context, '$e', error: true);
    }
  }

  Future<void> _disapprove(BuildContext context, WidgetRef ref, String lotId) async {
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(tr(d, 'Disapprove sample')),
        content: TextField(
          controller: note,
          autofocus: true,
          minLines: 2,
          maxLines: 4,
          decoration: InputDecoration(labelText: tr(d, 'Reason / remarks'), hintText: tr(d, 'What should be changed?'), border: const OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr(d, 'Cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(d, true),
            child: Text(tr(d, 'Send back')),
          ),
        ],
      ),
    );
    if (ok == true) {
      try {
        await ref.read(lotsRepo).rejectSample(lotId, note: note.text.trim());
        if (context.mounted) showSnack(context, tr(context, 'Sample sent back'));
      } catch (e) {
        if (context.mounted) showSnack(context, '$e', error: true);
      }
    }
    note.dispose();
  }
}
