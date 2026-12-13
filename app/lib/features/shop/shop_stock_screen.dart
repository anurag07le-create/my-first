import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/core/i18n.dart';
import '../../core/format.dart';
import '../../core/tokens.dart';
import '../../models/shop.dart';
import '../../providers/providers.dart';
import '../common/widgets.dart';
import 'shop_search_screen.dart';

class ShopStockScreen extends ConsumerWidget {
  const ShopStockScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lotsA = ref.watch(shopLotsProvider);
    final challansA = ref.watch(shopChallansProvider);
    final bal = ref.watch(shopBalancesProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(tr(context, 'Stock')),
        actions: [
          shopSearchButton(context),
          IconButton(
            tooltip: tr(context, 'Refresh'),
            icon: const Icon(Icons.refresh),
            onPressed: () => refreshShop(ref),
          ),
        ],
      ),
      body: lotsA.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: '$e', onRetry: () => refreshShop(ref)),
        data: (lots) {
          final challans = challansA.valueOrNull ?? const [];
          // per-type received & balance
          final received = <String, num>{}; // fabricTypeId -> received
          final balance = <String, num>{};
          final names = <String, FabricType>{};
          for (final lot in lots) {
            final f = lot.fabric;
            if (f == null) continue;
            names[f.id] = f;
            received[f.id] = (received[f.id] ?? 0) + lot.metres;
            balance[f.id] = (balance[f.id] ?? 0) + (bal[lot.id] ?? 0);
          }
          num totTop = 0, totBottom = 0;
          for (final e in balance.entries) {
            if (names[e.key]?.isTop ?? true) {
              totTop += e.value;
            } else {
              totBottom += e.value;
            }
          }
          // with each jobber
          final withJobber = <String, num>{};
          for (final ch in challans) {
            final jn = ch.jobber?.name ?? (ch.isFactory ? 'Factory' : '');
            if (jn.isEmpty) continue;
            final used = ch.lines.fold<num>(0, (a, l) => a + l.metresUsed);
            if (used != 0) withJobber[jn] = (withJobber[jn] ?? 0) + used;
          }

          final tops = names.values.where((f) => f.isTop).toList()..sort((a, b) => a.name.compareTo(b.name));
          final bottoms = names.values.where((f) => !f.isTop).toList()..sort((a, b) => a.name.compareTo(b.name));

          return ListView(
            padding: const EdgeInsets.all(Gap.lg),
            children: [
              Row(children: [
                Expanded(child: StatTile(label: tr(context, 'Top in stock'), value: '${metres(totTop)} m', color: AppColors.info, icon: Icons.layers_outlined)),
                const HGap(Gap.md),
                Expanded(child: StatTile(label: tr(context, 'Bottom in stock'), value: '${metres(totBottom)} m', color: AppColors.danger, icon: Icons.layers)),
              ]),
              const VGap(Gap.lg),
              _typeSection(context, tr(context, 'Top material'), tops, received, balance, AppColors.info),
              _typeSection(context, tr(context, 'Bottom material'), bottoms, received, balance, AppColors.danger),
              const VGap(Gap.sm),
              SectionTitle(tr(context, 'With each cutting master')),
              AppCard(
                child: withJobber.isEmpty
                    ? Text(tr(context, 'Nothing handed over yet.'), style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))
                    : Column(
                        children: [
                          for (final e in (withJobber.entries.toList()..sort((a, b) => b.value.compareTo(a.value))))
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                                Text(e.key),
                                Text('${metres(e.value)} m', style: const TextStyle(fontWeight: FontWeight.w700)),
                              ]),
                            ),
                        ],
                      ),
              ),
              const VGap(Gap.xxl),
            ],
          );
        },
      ),
    );
  }

  Widget _typeSection(BuildContext context, String title, List<FabricType> types, Map<String, num> received, Map<String, num> balance, Color color) {
    if (types.isEmpty) return const SizedBox.shrink();
    final maxB = types.map((t) => (balance[t.id] ?? 0)).fold<num>(1, (a, b) => b > a ? b : a);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionTitle(title),
      AppCard(
        child: Column(
          children: [
            for (final t in types) ...[
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text(t.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text('${metres(balance[t.id] ?? 0)} m', style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
              const VGap(6),
              ClipRRect(
                borderRadius: BorderRadius.circular(Radii.pill),
                child: LinearProgressIndicator(
                  value: maxB <= 0 ? 0 : ((balance[t.id] ?? 0) / maxB).clamp(0, 1).toDouble(),
                  minHeight: 8,
                  backgroundColor: color.withValues(alpha: 0.12),
                  color: color,
                ),
              ),
              const VGap(4),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '${tr(context, 'Received')} ${metres(received[t.id] ?? 0)} m · ${tr(context, 'With cutting')} ${metres((received[t.id] ?? 0) - (balance[t.id] ?? 0))} m',
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13),
                ),
              ),
              if (t != types.last) const Divider(height: Gap.xl),
            ],
          ],
        ),
      ),
    ]);
  }
}
