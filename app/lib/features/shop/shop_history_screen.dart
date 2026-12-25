import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/core/i18n.dart';
import '../../core/format.dart';
import '../../core/tokens.dart';
import '../../models/shop.dart';
import '../../providers/providers.dart';
import '../common/widgets.dart';
import 'shop_challan_screen.dart';
import 'shop_search_screen.dart';

class ShopHistoryScreen extends ConsumerWidget {
  const ShopHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final challansA = ref.watch(shopChallansProvider);
    final lots = ref.watch(shopLotsProvider).valueOrNull ?? const [];
    final canDelete = ref.watch(profileProvider).valueOrNull?.canDeleteShop ?? false;
    final deleted = canDelete ? ref.watch(shopDeletedChallansProvider).valueOrNull : null;

    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'History')), actions: [shopSearchButton(context)]),
      body: challansA.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: '$e', onRetry: () => refreshShop(ref)),
        data: (challans) {
          // a Factory challan not yet sent to the factory has no lot to list
          final factoryLots = challans.where((c) => (c.isFactory && (c.lotId != null || c.closed)) || c.received).toList();
          // build a combined activity feed
          // (date, title, subtitle, challan that can be deleted from this row)
          final events = <(_DateKey, String, String, RawChallan?)>[];
          // inwards grouped
          final inwards = <String, RawInward>{};
          final byInward = <String, List<RawLot>>{};
          for (final lot in lots) {
            byInward.putIfAbsent(lot.inwardId, () => []).add(lot);
            if (lot.inward != null) inwards[lot.inwardId] = lot.inward!;
          }
          for (final e in inwards.entries) {
            final inw = e.value;
            final total = byInward[e.key]!.fold<num>(0, (a, l) => a + l.metres);
            events.add((
              _DateKey(inw.inwDate),
              '${tr(context, 'Inward')} · ${inw.fabric?.name ?? ''}',
              '${metres(total)} m · ${inw.party ?? tr(context, 'No party')}',
              null,
            ));
          }
          for (final ch in challans) {
            events.add((
              _DateKey(ch.chDate),
              '${tr(context, 'Challan')} ${ch.challanNo ?? '–'} → ${ch.isFactory ? tr(context, 'Factory') : (ch.jobber?.name ?? '')}',
              '${ch.piecesSent} ${tr(context, 'pcs')} · ${tr(context, 'Design')} ${ch.designNo ?? '–'}',
              canDelete && ch.jobType == 'outside' ? ch : null,
            ));
          }
          events.sort((a, b) => b.$1.compareTo(a.$1));

          return ListView(
            padding: const EdgeInsets.all(Gap.lg),
            children: [
              SectionTitle('${tr(context, 'Factory lots')} (${factoryLots.length})'),
              if (factoryLots.isEmpty)
                AppCard(child: Text(tr(context, 'No factory lots yet. A lot is created from a Factory challan or when goods are received.'), style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)))
              else
                for (final l in factoryLots) _factoryCard(context, l),
              const VGap(Gap.sm),
              SectionTitle(tr(context, 'Recent activity')),
              if (events.isEmpty)
                AppCard(child: Text(tr(context, 'Nothing yet.'), style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)))
              else
                AppCard(
                  child: Column(
                    children: [
                      for (var i = 0; i < events.length; i++) ...[
                        if (i > 0) const Divider(height: Gap.lg),
                        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(events[i].$2, style: const TextStyle(fontWeight: FontWeight.w600)),
                              Text(events[i].$3, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
                            ]),
                          ),
                          Text(dateOnly(events[i].$1.d), style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                          if (events[i].$4 != null)
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.delete_outline, color: AppColors.danger, size: 20),
                              tooltip: tr(context, 'Delete'),
                              onPressed: () => confirmDeleteChallan(context, ref, events[i].$4!),
                            ),
                        ]),
                      ],
                    ],
                  ),
                ),
              if (deleted != null)
                RecentlyDeletedSection(items: [
                  for (final ch in deleted)
                    (
                      title: '${tr(context, 'Challan')} ${ch.challanNo ?? '–'} → ${ch.jobber?.name ?? ''}',
                      subtitle: '${dateOnly(ch.chDate)} · ${ch.piecesSent} ${tr(context, 'pcs')} · ${tr(context, 'Design')} ${ch.designNo ?? '–'}',
                      onRestore: () => _restoreChallan(context, ref, ch.id),
                    ),
                ]),
              const VGap(Gap.xxl),
            ],
          );
        },
      ),
    );
  }

  Future<void> _restoreChallan(BuildContext context, WidgetRef ref, String id) async {
    try {
      await ref.read(shopRepo).restoreChallan(id);
      refreshShop(ref);
      if (context.mounted) showSnack(context, tr(context, 'Restored'));
    } catch (e) {
      if (context.mounted) showSnack(context, '$e', error: true);
    }
  }

  Widget _factoryCard(BuildContext context, RawChallan ch) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.md),
      child: AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('FL-${ch.factoryLotNo ?? '?'}${ch.designNo?.isNotEmpty == true ? ' · ${tr(context, 'Design')} ${ch.designNo}' : ''}', style: const TextStyle(fontWeight: FontWeight.w800)),
            Text('${ch.received ? ch.piecesReceived : ch.piecesSent} ${tr(context, 'pcs')}', style: const TextStyle(fontWeight: FontWeight.w700)),
          ]),
          const VGap(2),
          Text('${ch.isFactory ? tr(context, 'Made in factory') : '${tr(context, 'Received from')} ${ch.jobber?.name ?? ''}'} · ${dateOnly(ch.received ? ch.recvDate : ch.chDate)}',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
          const VGap(4),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final l in ch.lines)
              StatusPill(
                '${l.colour} · ${(l.recvSizes ?? l.sizes).fold(0, (a, b) => a + b)}',
                fg: Theme.of(context).colorScheme.onSurfaceVariant,
                bg: Theme.of(context).colorScheme.surfaceContainerHighest,
              ),
          ]),
        ]),
      ),
    );
  }
}

class _DateKey implements Comparable<_DateKey> {
  final DateTime? d;
  _DateKey(this.d);
  @override
  int compareTo(_DateKey other) => (d ?? DateTime(2000)).compareTo(other.d ?? DateTime(2000));
}
