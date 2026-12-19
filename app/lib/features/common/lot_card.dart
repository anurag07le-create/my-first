import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/core/i18n.dart';
import '../../core/format.dart';
import '../../core/tokens.dart';
import '../../data/storage_repo.dart';
import '../../models/lot.dart';
import '../../providers/providers.dart';
import 'supa_image.dart';
import 'widgets.dart';

/// The lot's current stage label. "Open" until any piece is assigned/started,
/// then the earliest stage the work has reached.
String lotStageLabel(BuildContext context, List<LotLine> lines) {
  final started = lines.where((l) => l.stage >= 1).map((l) => l.stage).toList();
  if (started.isEmpty) return tr(context, 'Open');
  final s = started.reduce((a, b) => a < b ? a : b);
  return switch (s) {
    1 => tr(context, 'Stitching'),
    2 => tr(context, 'QC'),
    3 => tr(context, 'Trimming'),
    4 => tr(context, 'Press'),
    _ => tr(context, 'Packed'),
  };
}

/// Age colour for an open / in-working lot: green up to 10 days old, amber up
/// to 25, red beyond. Flags lots that have been sitting too long.
(Color, Color) lotAgeColours(DateTime? createdAt) {
  final days = createdAt == null ? 0 : DateTime.now().difference(createdAt).inDays;
  if (days > 25) return (AppColors.danger, AppColors.dangerBg);
  if (days > 10) return (AppColors.warning, AppColors.warningBg);
  return (AppColors.success, AppColors.successBg);
}

/// Compact lot summary row.
class LotCard extends ConsumerWidget {
  final Lot lot;
  final String masterName;
  final VoidCallback? onTap;
  const LotCard({super.key, required this.lot, this.masterName = '', this.onTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context).textTheme;
    final muted = TextStyle(color: scheme.onSurfaceVariant, fontSize: 13);
    final colours = lot.colours.join(', ');

    Widget pill;
    if (lot.isClosed) {
      pill = StatusPill(tr(context, 'Closed'), fg: scheme.onSurfaceVariant, bg: scheme.surfaceContainerHighest);
    } else {
      final lines = ref.watch(lotLinesProvider(lot.id)).valueOrNull ?? const <LotLine>[];
      final (fg, bg) = lotAgeColours(lot.createdAt);
      pill = StatusPill(lotStageLabel(context, lines), fg: fg, bg: bg);
    }

    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          SupaImage(
            bucket: StorageRepo.lotBucket,
            path: lot.photoUrl,
            width: 48,
            height: 48,
            radius: 10,
          ),
          const HGap(Gap.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Lot ${lotLabel(lot.lotNo)}',
                    style: theme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                Text(
                  'Design ${lot.designNo}${colours.isEmpty ? '' : ' · $colours'}',
                  style: muted,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (masterName.isNotEmpty)
                  Text('cut by $masterName', style: muted, maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          const HGap(Gap.sm),
          pill,
        ],
      ),
    );
  }
}
