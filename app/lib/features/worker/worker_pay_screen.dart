import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/l10n/app_localizations.dart';
import 'package:my_first/core/i18n.dart';
import '../../core/tokens.dart';
import '../../models/enums.dart';
import '../../models/lot.dart';
import '../../providers/providers.dart';
import '../common/widgets.dart';

/// One role's earning on a lot for the logged-in worker.
class _Earn {
  final String role; // Stitching / Trimming / Packing / Cutting
  final Map<String, int> sizes = {}; // size -> pieces
  int pieces = 0;
  num amount = 0;
  _Earn(this.role);
}

String _money(num n) {
  final r = (n * 100).round() / 100;
  return r == r.roundToDouble() ? r.toStringAsFixed(0) : r.toStringAsFixed(2);
}

/// A worker's own pay: for every lot they worked on, the pieces, sizes and the
/// amount they earned (rate from their own override, falling back to the lot
/// rate). Money is computed from readable lot rates — payments stay admin-only.
class WorkerPayScreen extends ConsumerWidget {
  const WorkerPayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L.of(context);
    final myId = ref.watch(myWorkerIdProvider).valueOrNull;
    final myRates = ref.watch(myWorkerRatesProvider).valueOrNull ?? const <String, num>{};
    final paidByLot = ref.watch(myPaidByLotProvider).valueOrNull ?? const <String, num>{};
    final lots = ref.watch(lotsProvider).valueOrNull ?? const <Lot>[];
    final cutoff45 = DateTime.now().subtract(const Duration(days: 45));

    final scheme = Theme.of(context).colorScheme;
    if (myId == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l.myPay)),
        body: const Center(child: LoadingView()),
      );
    }

    num grand = 0;
    num grandPaid = 0;
    final cards = <Widget>[];
    for (final lot in lots) {
      // Last 45 days on this screen; older earnings live in the admin's reports.
      if (lot.createdAt != null && lot.createdAt!.isBefore(cutoff45)) continue;
      final lines = ref.watch(lotLinesProvider(lot.id)).valueOrNull ?? const <LotLine>[];
      final groups = ref.watch(lotGroupsProvider(lot.id)).valueOrNull ?? const <LotGroup>[];
      if (lines.isEmpty) continue;
      final gtype = {for (final g in groups) g.id: g.type};
      GarmentType gt(LotLine x) => gtype[x.groupId] ?? GarmentType.top;
      num rate(String dept, GarmentType t) =>
          myRates['${dept}_${t.db}'] ?? lot.rates['${dept}_${t.db}'] ?? 0;

      final earns = <_Earn>[];
      void accrue(_Earn e, LotLine x, int pcs, String dept) {
        if (pcs <= 0) return;
        e.pieces += pcs;
        e.sizes[x.size] = (e.sizes[x.size] ?? 0) + pcs;
        e.amount += pcs * rate(dept, gt(x));
      }

      // Cutting (the lot's cutting master)
      if (lot.masterId == myId) {
        final e = _Earn(tr(context, 'Cutting'));
        for (final x in lines) {
          accrue(e, x, x.qty, 'cut');
        }
        if (e.pieces > 0) earns.add(e);
      }
      // Stitching (jobber), Trimming (trimmer), Packing (packer)
      final stitch = _Earn(tr(context, 'Stitching'));
      final trim = _Earn(tr(context, 'Trimming'));
      final pack = _Earn(tr(context, 'Packing'));
      for (final x in lines) {
        if (x.jobberId == myId && x.stage >= 2) accrue(stitch, x, x.q2, 'stitch');
        if (x.trimmerId == myId && x.stage >= 4) accrue(trim, x, x.q3, 'trim');
        if (x.packerId == myId && x.stage >= 5) accrue(pack, x, x.q4, 'iron');
      }
      for (final e in [stitch, trim, pack]) {
        if (e.pieces > 0) earns.add(e);
      }

      if (earns.isEmpty) continue;
      final lotTotal = earns.fold<num>(0, (a, e) => a + e.amount);
      final paid = paidByLot[lot.id] ?? 0;
      grand += lotTotal;
      grandPaid += (paid > lotTotal ? lotTotal : paid);
      cards.add(_lotCard(context, lot, earns, lotTotal, paid));
    }
    final outstanding = grand - grandPaid;

    return Scaffold(
      appBar: AppBar(title: Text(l.myPay)),
      body: cards.isEmpty
          ? EmptyState(
              icon: Icons.account_balance_wallet_outlined,
              title: tr(context, 'No pay yet'),
              subtitle: tr(context, 'Your earnings show here once your completed work is approved.'),
            )
          : ListView(
              padding: const EdgeInsets.all(Gap.lg),
              children: [
                StatTile(
                  icon: Icons.payments_outlined,
                  label: tr(context, 'Earned (last 45 days)'),
                  value: '₹${_money(grand)}',
                  color: AppColors.success,
                ),
                const VGap(Gap.sm),
                Row(children: [
                  Expanded(child: _miniStat(context, tr(context, 'Paid'), '₹${_money(grandPaid)}', AppColors.success)),
                  const HGap(Gap.sm),
                  Expanded(child: _miniStat(context, tr(context, 'Unpaid'), '₹${_money(outstanding)}', AppColors.danger)),
                ]),
                const VGap(Gap.md),
                ...cards,
                const VGap(Gap.sm),
                Text(tr(context, 'Green is paid, red is unpaid. Showing the last 45 days — older earnings are in the admin reports.'),
                    style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12)),
                const VGap(80),
              ],
            ),
    );
  }

  Widget _miniStat(BuildContext context, String label, String value, Color color) => Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(10)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
          Text(value, style: TextStyle(color: color, fontSize: 18, fontWeight: FontWeight.w800)),
        ]),
      );

  Widget _lotCard(BuildContext context, Lot lot, List<_Earn> earns, num total, num paid) {
    final scheme = Theme.of(context).colorScheme;
    final fullyPaid = total > 0 && paid >= total;
    final partPaid = paid > 0 && paid < total;
    final statusColor = fullyPaid ? AppColors.success : (partPaid ? AppColors.warning : AppColors.danger);
    final statusText = fullyPaid ? tr(context, 'Paid') : (partPaid ? tr(context, 'Part paid') : tr(context, 'Unpaid'));
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.md),
      child: AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Expanded(
              child: Text('${tr(context, 'Lot')} ${lot.lotNo}${lot.designNo.isEmpty ? '' : ' · ${lot.designNo}'}',
                  style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
            StatusPill(statusText, fg: statusColor, bg: statusColor.withValues(alpha: 0.12)),
            const HGap(Gap.sm),
            Text('₹${_money(total)}', style: TextStyle(fontWeight: FontWeight.w800, color: statusColor)),
          ]),
          const VGap(Gap.sm),
          for (final e in earns)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text('${e.role} · ${e.pieces} ${tr(context, 'pcs')}', style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text('₹${_money(e.amount)}', style: const TextStyle(fontWeight: FontWeight.w700)),
                ]),
                Text(
                  e.sizes.entries.map((s) => '${s.key} ${s.value}').join(' · '),
                  style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
                ),
              ]),
            ),
        ]),
      ),
    );
  }
}
