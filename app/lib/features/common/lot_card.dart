import 'package:flutter/material.dart';
import 'package:my_first/core/i18n.dart';
import '../../core/format.dart';
import '../../core/tokens.dart';
import '../../data/storage_repo.dart';
import '../../models/lot.dart';
import 'supa_image.dart';
import 'widgets.dart';

/// Compact lot summary row.
class LotCard extends StatelessWidget {
  final Lot lot;
  final String masterName;
  final VoidCallback? onTap;
  const LotCard({super.key, required this.lot, this.masterName = '', this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context).textTheme;
    final muted = TextStyle(color: scheme.onSurfaceVariant, fontSize: 13);
    final colours = lot.colours.join(', ');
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
          lot.isClosed
              ? StatusPill(tr(context, 'Closed'), fg: scheme.onSurfaceVariant, bg: scheme.surfaceContainerHighest)
              : StatusPill(tr(context, 'Open'), fg: AppColors.success, bg: AppColors.successBg),
        ],
      ),
    );
  }
}
