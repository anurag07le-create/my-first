import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/core/i18n.dart';
import '../../core/format.dart';
import '../../core/tokens.dart';
import '../../models/lot.dart';
import '../../providers/providers.dart';
import '../common/lot_card.dart';
import '../common/widgets.dart';
import 'lot_detail_screen.dart';
import 'new_lot_screen.dart';

class LotsListScreen extends ConsumerStatefulWidget {
  const LotsListScreen({super.key});
  @override
  ConsumerState<LotsListScreen> createState() => _LotsListScreenState();
}

class _LotsListScreenState extends ConsumerState<LotsListScreen> {
  String _q = '';

  bool _matches(Lot l) {
    final q = _q.trim().toLowerCase();
    if (q.isEmpty) return true;
    return lotLabel(l.lotNo).toLowerCase().contains(q) ||
        l.lotNo.toString() == q ||
        l.challanNo.toLowerCase().contains(q) ||
        l.designNo.toLowerCase().contains(q) ||
        l.colours.any((c) => c.toLowerCase().contains(q));
  }

  @override
  Widget build(BuildContext context) {
    final lots = ref.watch(lotsProvider);
    final workers = ref.watch(workerMapProvider);
    final readOnly = ref.watch(profileProvider).valueOrNull?.readOnly ?? false;
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Lots'))),
      floatingActionButton: readOnly
          ? null
          : FloatingActionButton.extended(
              onPressed: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => const NewLotScreen())),
              icon: const Icon(Icons.add),
              label: Text(tr(context, 'New lot')),
            ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.sm),
            child: TextField(
              onChanged: (v) => setState(() => _q = v),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: tr(context, 'Search lot, challan, design, colour'),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          Expanded(
            child: lots.when(
              loading: () => const LoadingView(),
              error: (e, _) => ErrorView(
                  message: 'Could not load lots.\n$e',
                  onRetry: () => ref.invalidate(lotsProvider)),
              data: (all) {
                if (all.isEmpty) {
                  return EmptyState(
                      icon: Icons.inventory_2_outlined,
                      title: tr(context, 'No lots yet'),
                      subtitle: tr(context, 'Tap "New lot" to create the first one.'));
                }
                final list = all.where(_matches).toList();
                if (list.isEmpty) {
                  return EmptyState(
                      icon: Icons.search_off, title: tr(context, 'No matching lots'));
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.xs, Gap.lg, 96),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const VGap(Gap.sm),
                  itemBuilder: (_, i) {
                    final lot = list[i];
                    return LotCard(
                      lot: lot,
                      masterName: workers[lot.masterId]?.fullName ?? '',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => LotDetailScreen(lotId: lot.id)),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
