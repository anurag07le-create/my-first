import 'package:my_first/core/i18n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/core/tokens.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import 'package:my_first/data/storage_repo.dart';
import 'package:my_first/features/common/supa_image.dart';
import 'package:my_first/features/common/widgets.dart';
import 'package:my_first/models/worker.dart';
import 'package:my_first/providers/providers.dart';

import 'worker_detail_screen.dart';
import 'worker_form_screen.dart';

/// People directory: worker cards with photo, phone, work types.
class PeopleScreen extends ConsumerWidget {
  const PeopleScreen({super.key});

  Future<void> _delete(BuildContext context, WidgetRef ref, Worker w) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr(ctx, 'Delete person?')),
        content: Text('${w.fullName} will be removed. This cannot be undone.'),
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
      await ref.read(workersRepo).remove(w.id);
      if (context.mounted) showSnack(context, 'Removed ${w.fullName}');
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
    final workers = ref.watch(workersProvider);
    final readOnly = ref.watch(profileProvider).valueOrNull?.readOnly ?? false;
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Team'))),
      floatingActionButton: readOnly
          ? null
          : FloatingActionButton.extended(
              onPressed: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => const WorkerFormScreen())),
              icon: const Icon(Icons.person_add_alt_1),
              label: Text(tr(context, 'Add person')),
            ),
      body: workers.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
            message: '${tr(context, 'Could not load people.')}\n$e',
            onRetry: () => ref.invalidate(workersProvider)),
        data: (list) {
          if (list.isEmpty) {
            return EmptyState(
              icon: Icons.groups_outlined,
              title: tr(context, 'No people yet'),
              subtitle: tr(context, 'Tap "Add person" to add your first worker.'),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.lg, Gap.lg, 96),
            itemCount: list.length,
            separatorBuilder: (_, __) => const VGap(Gap.md),
            itemBuilder: (_, i) => _WorkerCard(
              worker: list[i],
              onOpen: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => WorkerDetailScreen(workerId: list[i].id))),
              onEdit: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => WorkerFormScreen(workerId: list[i].id))),
              onDelete: () => _delete(context, ref, list[i]),
            ),
          );
        },
      ),
    );
  }
}

class _WorkerCard extends StatelessWidget {
  final Worker worker;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  const _WorkerCard(
      {required this.worker, required this.onOpen, required this.onEdit, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final w = worker;
    return AppCard(
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipOval(
                child: SupaImage(
                  bucket: StorageRepo.workerBucket,
                  path: w.photoUrl,
                  width: 44,
                  height: 44,
                  radius: 22,
                ),
              ),
              const HGap(Gap.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(w.fullName,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    SelectableText(w.mobile,
                        style: TextStyle(color: scheme.onSurfaceVariant)),
                    if ((w.alterNo ?? '').isNotEmpty)
                      Text('${tr(context, 'Alter number')}: ${w.alterNo}',
                          style: const TextStyle(
                              color: AppColors.primary, fontSize: 12, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ],
          ),
          if (w.types.isNotEmpty) ...[
            const VGap(Gap.sm),
            Wrap(
              spacing: Gap.sm,
              runSpacing: Gap.xs,
              children: [
                for (final t in w.types)
                  StatusPill(t.label,
                      fg: scheme.onSecondaryContainer, bg: scheme.secondaryContainer),
              ],
            ),
          ],
          const VGap(Gap.xs),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined),
                label: Text(tr(context, 'Edit')),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48), foregroundColor: AppColors.danger),
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline),
                label: Text(tr(context, 'Delete')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
