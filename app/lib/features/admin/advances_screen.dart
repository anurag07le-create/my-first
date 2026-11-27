import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/core/i18n.dart';
import '../../core/format.dart';
import '../../core/tokens.dart';
import '../../models/worker.dart';
import '../../providers/providers.dart';
import '../common/widgets.dart';

/// Worker advances / loans: give an advance, see outstanding balances, record
/// repayments. (Repayments can also be taken from pay on the Pay screen.)
class AdvancesScreen extends ConsumerWidget {
  const AdvancesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workers = ref.watch(workersProvider).valueOrNull ?? const <Worker>[];
    final bal = ref.watch(advanceBalanceProvider);
    final active = workers.where((w) => w.isActive).toList()
      ..sort((a, b) => a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase()));
    final withBal = active.where((w) => (bal[w.id] ?? 0) > 0).toList();
    final total = bal.values.where((v) => v > 0).fold<num>(0, (a, b) => a + b);

    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Advances'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _give(context, ref, active, null),
        icon: const Icon(Icons.add),
        label: Text(tr(context, 'Give advance')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(Gap.lg),
        children: [
          AppCard(
            child: Row(children: [
              const Icon(Icons.account_balance_wallet_outlined, color: AppColors.primary),
              const HGap(Gap.md),
              Expanded(child: Text(tr(context, 'Total advances outstanding'), style: Theme.of(context).textTheme.bodyMedium)),
              Text(money(total),
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: AppColors.primary)),
            ]),
          ),
          SectionTitle(tr(context, 'Workers with an advance')),
          if (withBal.isEmpty)
            SizedBox(height: 160, child: EmptyState(icon: Icons.check_circle_outline, title: tr(context, 'No outstanding advances'))),
          for (final w in withBal)
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.sm),
              child: AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(w.fullName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                    Text(money(bal[w.id] ?? 0),
                        style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.warning, fontSize: 16)),
                  ]),
                  const VGap(Gap.sm),
                  Row(children: [
                    Expanded(child: OutlinedButton(onPressed: () => _repay(context, ref, w, bal[w.id] ?? 0), child: Text(tr(context, 'Record repayment')))),
                    const HGap(Gap.sm),
                    Expanded(child: OutlinedButton(onPressed: () => _give(context, ref, active, w), child: Text(tr(context, 'Give more')))),
                  ]),
                ]),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _give(BuildContext context, WidgetRef ref, List<Worker> workers, Worker? preset) async {
    final amount = TextEditingController();
    final note = TextEditingController();
    Worker? sel = preset ?? (workers.isNotEmpty ? workers.first : null);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(tr(context, 'Give advance')),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            if (preset == null)
              DropdownButtonFormField<Worker>(
                initialValue: sel,
                isExpanded: true,
                decoration: InputDecoration(labelText: tr(context, 'Worker')),
                items: workers.map((w) => DropdownMenuItem(value: w, child: Text(w.fullName))).toList(),
                onChanged: (v) => setS(() => sel = v),
              )
            else
              Align(alignment: Alignment.centerLeft, child: Text(preset.fullName, style: const TextStyle(fontWeight: FontWeight.w700))),
            const VGap(Gap.sm),
            TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: tr(context, 'Amount'), prefixText: '₹ ')),
            const VGap(Gap.sm),
            TextField(controller: note, decoration: InputDecoration(labelText: tr(context, 'Note (optional)'))),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr(context, 'Cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr(context, 'Give'))),
          ],
        ),
      ),
    );
    if (ok != true || sel == null) return;
    final amt = num.tryParse(amount.text.trim()) ?? 0;
    if (amt <= 0) {
      if (context.mounted) showSnack(context, tr(context, 'Enter a valid amount.'), error: true);
      return;
    }
    try {
      await ref.read(advancesRepo).give(sel!.id, amt, note.text.trim().isEmpty ? null : note.text.trim());
      if (context.mounted) showSnack(context, 'Advance of ${money(amt)} given to ${sel!.fullName}');
    } catch (e) {
      if (context.mounted) showSnack(context, '$e', error: true);
    }
  }

  Future<void> _repay(BuildContext context, WidgetRef ref, Worker w, num balance) async {
    final amount = TextEditingController(text: balance == balance.roundToDouble() ? balance.toInt().toString() : balance.toString());
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Repayment from ${w.fullName}'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('${tr(context, 'Outstanding')}: ${money(balance)}'),
          const VGap(Gap.sm),
          TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: tr(context, 'Amount repaid'), prefixText: '₹ ')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr(context, 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr(context, 'Record'))),
        ],
      ),
    );
    if (ok != true) return;
    final amt = num.tryParse(amount.text.trim()) ?? 0;
    if (amt <= 0) {
      if (context.mounted) showSnack(context, tr(context, 'Enter a valid amount.'), error: true);
      return;
    }
    try {
      await ref.read(advancesRepo).repay(w.id, amt, null);
      if (context.mounted) showSnack(context, 'Recorded ${money(amt)} repayment');
    } catch (e) {
      if (context.mounted) showSnack(context, '$e', error: true);
    }
  }
}
