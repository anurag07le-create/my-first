import 'package:my_first/core/i18n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/tokens.dart';
import '../../models/enums.dart';
import '../../models/payment.dart';
import '../../providers/providers.dart';
import '../common/widgets.dart';

enum _Filter { unpaid, paid, all }

class PayScreen extends ConsumerStatefulWidget {
  const PayScreen({super.key});
  @override
  ConsumerState<PayScreen> createState() => _PayScreenState();
}

class _PayScreenState extends ConsumerState<PayScreen> {
  _Filter _filter = _Filter.unpaid;
  bool _busy = false;

  Future<void> _payAll(String name, List<PayItem> unpaid) async {
    final total = unpaid.fold<num>(0, (a, i) => a + i.due);
    final workerId = unpaid.first.workerId;
    final balance = ref.read(advanceBalanceProvider)[workerId] ?? 0;
    final num cap = balance > 0 ? (balance < total ? balance : total) : 0;
    PayMode mode = PayMode.cash;
    String adj = 'none'; // none | half | full | custom
    num custom = 0;
    num deductFor() {
      switch (adj) {
        case 'half':
          return (cap / 2).round();
        case 'full':
          return cap;
        case 'custom':
          return custom < 0 ? 0 : (custom > cap ? cap : custom);
        default:
          return 0;
      }
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final deduct = deductFor();
          return AlertDialog(
            title: Text('Pay ${money(total)} to $name'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr(ctx, 'Payment mode')),
                  const VGap(Gap.sm),
                  SegmentedButton<PayMode>(
                    segments: [
                      ButtonSegment(value: PayMode.cash, label: Text(tr(ctx, 'Cash')), icon: const Icon(Icons.payments_outlined)),
                      ButtonSegment(value: PayMode.upi, label: Text(tr(ctx, 'UPI')), icon: const Icon(Icons.qr_code_2)),
                    ],
                    selected: {mode},
                    onSelectionChanged: (s) => setS(() => mode = s.first),
                  ),
                  if (cap > 0) ...[
                    const VGap(Gap.lg),
                    Text(tr(ctx, 'Adjust advance'), style: const TextStyle(fontWeight: FontWeight.w700)),
                    const VGap(Gap.xs),
                    Text('Outstanding advance: ${money(balance)}',
                        style: TextStyle(color: Theme.of(ctx).colorScheme.onSurfaceVariant)),
                    const VGap(Gap.sm),
                    Wrap(
                      spacing: Gap.sm,
                      runSpacing: Gap.sm,
                      children: [
                        for (final o in const [
                          ('none', 'None'),
                          ('half', 'Half'),
                          ('full', 'Full'),
                          ('custom', 'Custom'),
                        ])
                          ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 48),
                            child: ChoiceChip(
                              label: Text(tr(ctx, o.$2)),
                              selected: adj == o.$1,
                              onSelected: (_) => setS(() => adj = o.$1),
                            ),
                          ),
                      ],
                    ),
                    if (adj == 'custom') ...[
                      const VGap(Gap.sm),
                      TextField(
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(
                          labelText: 'Amount to deduct (max ${money(cap)})',
                          prefixText: '₹ ',
                        ),
                        onChanged: (v) => setS(() => custom = num.tryParse(v.trim()) ?? 0),
                      ),
                    ],
                    const VGap(Gap.md),
                    Text(
                      'Pays ${money(total - deduct)} cash, ${money(deduct)} to advance.',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr(ctx, 'Cancel'))),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr(ctx, 'Confirm'))),
            ],
          );
        },
      ),
    );
    if (ok != true || !mounted) return;
    final deduct = deductFor();
    setState(() => _busy = true);
    try {
      await ref.read(paymentsRepo).markPaid(unpaid, mode: mode);
      if (deduct > 0) {
        await ref.read(advancesRepo).repay(workerId, deduct, 'Adjusted from pay');
      }
      ref.invalidate(duesProvider);
      if (mounted) {
        showSnack(context,
            'Paid ${money(total)} to $name${deduct > 0 ? ', ${money(deduct)} kept against advance' : ''}');
      }
    } catch (e) {
      if (mounted) showSnack(context, '${tr(context, 'Payment failed')}: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dues = ref.watch(duesProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(context, 'Pay')),
        actions: [
          IconButton(
            tooltip: tr(context, 'Payment history'),
            icon: const Icon(Icons.history),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const _HistoryScreen()),
            ),
          ),
        ],
      ),
      body: dues.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: '$e', onRetry: () => ref.invalidate(duesProvider)),
        data: (items) => _body(context, items),
      ),
    );
  }

  Widget _body(BuildContext context, List<PayItem> items) {
    final outstanding = items.fold<num>(0, (a, i) => a + i.due);
    final paidTotal = items.fold<num>(0, (a, i) => a + (i.paid < i.amount ? i.paid : i.amount));

    final shown = items.where((i) => switch (_filter) {
          _Filter.unpaid => i.due > 0,
          _Filter.paid => i.due <= 0,
          _Filter.all => true,
        });
    final byPerson = <String, List<PayItem>>{};
    for (final i in shown) {
      (byPerson[i.payeeName.isEmpty ? 'Unknown' : i.payeeName] ??= []).add(i);
    }
    final names = byPerson.keys.toList()..sort();

    return RefreshIndicator(
      onRefresh: () async => ref.refresh(duesProvider.future),
      child: ListView(
        padding: const EdgeInsets.all(Gap.lg),
        children: [
          Row(
            children: [
              Expanded(
                child: StatTile(
                    label: tr(context, 'Outstanding'),
                    value: money(outstanding),
                    color: AppColors.warning,
                    icon: Icons.account_balance_wallet_outlined),
              ),
              const HGap(Gap.md),
              Expanded(
                child: StatTile(
                    label: tr(context, 'Paid'),
                    value: money(paidTotal),
                    color: AppColors.success,
                    icon: Icons.check_circle_outline),
              ),
            ],
          ),
          const VGap(Gap.lg),
          SegmentedButton<_Filter>(
            segments: [
              ButtonSegment(value: _Filter.unpaid, label: Text(tr(context, 'Unpaid'))),
              ButtonSegment(value: _Filter.paid, label: Text(tr(context, 'Paid'))),
              ButtonSegment(value: _Filter.all, label: Text(tr(context, 'All'))),
            ],
            selected: {_filter},
            onSelectionChanged: (s) => setState(() => _filter = s.first),
          ),
          const VGap(Gap.lg),
          if (names.isEmpty)
            SizedBox(
              height: 280,
              child: EmptyState(
                icon: Icons.payments_outlined,
                title: tr(context, 'Nothing here'),
                subtitle: tr(context, 'No payments match this filter.'),
              ),
            ),
          for (final name in names) ...[
            _PersonCard(
              name: name,
              items: byPerson[name]!,
              busy: _busy,
              onPay: (unpaid) => _payAll(name, unpaid),
            ),
            const VGap(Gap.md),
          ],
        ],
      ),
    );
  }
}

class _PersonCard extends ConsumerWidget {
  final String name;
  final List<PayItem> items;
  final bool busy;
  final void Function(List<PayItem> unpaid) onPay;
  const _PersonCard({required this.name, required this.items, required this.busy, required this.onPay});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final num advBal = items.isEmpty ? 0 : (ref.watch(advanceBalanceProvider)[items.first.workerId] ?? 0);
    final unpaid = items.where((i) => i.due > 0).toList();
    final totalDue = unpaid.fold<num>(0, (a, i) => a + i.due);
    final lotCount = items.map((i) => i.lotId).toSet().length;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                    Text('$lotCount ${lotCount == 1 ? 'lot' : 'lots'}',
                        style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
                  ],
                ),
              ),
              Text(money(totalDue),
                  style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: totalDue > 0 ? AppColors.warning : AppColors.success)),
            ],
          ),
          if (advBal > 0) ...[
            const VGap(Gap.xs),
            Text('${tr(context, 'Advance outstanding')}: ${money(advBal)}',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: AppColors.warning, fontWeight: FontWeight.w600)),
          ],
          const Divider(height: Gap.xl),
          for (final i in items) _ItemRow(item: i),
          if (unpaid.isNotEmpty) ...[
            const VGap(Gap.sm),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                onPressed: busy ? null : () => onPay(unpaid),
                icon: const Icon(Icons.check),
                label: Text('Mark ${money(totalDue)} paid'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  final PayItem item;
  const _ItemRow({required this.item});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fullyPaid = item.due <= 0;
    final partly = !fullyPaid && item.paid > 0;
    final (label, fg, bg) = fullyPaid
        ? (tr(context, 'Paid'), AppColors.success, AppColors.successBg)
        : partly
            ? (tr(context, 'Due'), AppColors.warning, AppColors.warningBg)
            : (tr(context, 'Unpaid'), AppColors.danger, AppColors.dangerBg);
    final sub = [
      '${item.pieces} pcs',
      if (item.calc != null && item.calc!.isNotEmpty) item.calc!,
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Gap.sm),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Lot ${lotLabel(item.lotNo)} · ${item.kind}',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(sub, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
          const HGap(Gap.sm),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(money(fullyPaid ? item.amount : item.due),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              const VGap(Gap.xs),
              StatusPill(label, fg: fg, bg: bg),
            ],
          ),
        ],
      ),
    );
  }
}

final _historyProvider = FutureProvider.autoDispose((ref) => ref.read(paymentsRepo).history());

class _HistoryScreen extends ConsumerWidget {
  const _HistoryScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workers = ref.watch(workerMapProvider);
    final lots = ref.watch(lotsProvider).valueOrNull ?? const [];
    final lotNo = {for (final l in lots) l.id: l.lotNo};

    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Payment history'))),
      body: FutureBuilder<List<Payment>>(
        future: ref.watch(_historyProvider.future),
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const LoadingView();
          if (snap.hasError) return ErrorView(message: '${snap.error}');
          final list = snap.data ?? const [];
          if (list.isEmpty) {
            return EmptyState(
                icon: Icons.history, title: tr(context, 'No payments yet'), subtitle: tr(context, 'Recorded payments appear here.'));
          }
          return ListView.separated(
            padding: const EdgeInsets.all(Gap.lg),
            itemCount: list.length,
            separatorBuilder: (_, __) => const VGap(Gap.sm),
            itemBuilder: (_, i) {
              final p = list[i];
              final who = workers[p.workerId]?.fullName ?? '';
              final no = lotNo[p.lotId];
              return AppCard(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(who.isEmpty ? tr(context, 'Unknown') : who,
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text(
                            [
                              if (no != null) 'Lot ${lotLabel(no)}',
                              p.kind,
                              p.mode.label,
                            ].where((s) => s.isNotEmpty).join(' · '),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          Text(dateShort(p.paidAt),
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                        ],
                      ),
                    ),
                    Text(money(p.amount), style: const TextStyle(fontWeight: FontWeight.w800)),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
