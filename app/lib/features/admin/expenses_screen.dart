import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/core/i18n.dart';
import '../../core/format.dart';
import '../../core/tokens.dart';
import '../../models/expense.dart';
import '../../providers/providers.dart';
import '../common/widgets.dart';

class ExpensesScreen extends ConsumerWidget {
  const ExpensesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expA = ref.watch(expensesProvider);
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Expenses & salaries'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context, ref),
        icon: const Icon(Icons.add),
        label: Text(tr(context, 'Add')),
      ),
      body: expA.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: '$e'),
        data: (items) {
          final now = DateTime.now();
          num monthTotal = 0, salaryTotal = 0;
          for (final x in items) {
            final d = x.spentOn;
            if (d != null && d.year == now.year && d.month == now.month) {
              monthTotal += x.amount;
              if (x.isSalary) salaryTotal += x.amount;
            }
          }
          return ListView(
            padding: const EdgeInsets.all(Gap.lg),
            children: [
              Row(children: [
                Expanded(child: StatTile(label: tr(context, 'This month'), value: money(monthTotal), color: AppColors.danger, icon: Icons.trending_down)),
                const HGap(Gap.md),
                Expanded(child: StatTile(label: tr(context, 'Salaries this month'), value: money(salaryTotal), color: AppColors.info, icon: Icons.badge_outlined)),
              ]),
              const VGap(Gap.lg),
              if (items.isEmpty)
                EmptyState(icon: Icons.receipt_long_outlined, title: tr(context, 'No expenses yet.'), subtitle: tr(context, 'Add vendor bills, rent, electricity and manager salaries.'))
              else
                for (final x in items) _row(context, ref, x),
              const VGap(Gap.xxl),
            ],
          );
        },
      ),
    );
  }

  Widget _row(BuildContext context, WidgetRef ref, Expense x) {
    final subtitle = [
      if (x.payee?.isNotEmpty == true) x.payee,
      if (x.isSalary && x.period?.isNotEmpty == true) x.period,
      if (x.billNo?.isNotEmpty == true) 'Bill ${x.billNo}',
      dateOnly(x.spentOn),
    ].whereType<String>().join(' · ');
    return Card(
      margin: const EdgeInsets.only(bottom: Gap.sm),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: _kindColor(x.kind).withValues(alpha: 0.15),
          child: Icon(_kindIcon(x.kind), color: _kindColor(x.kind), size: 20),
        ),
        title: Text(Expense.kindLabel(x.kind), style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(money(x.amount), style: const TextStyle(fontWeight: FontWeight.w800)),
          IconButton(
            icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.danger),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (d) => AlertDialog(
                  title: Text(tr(d, 'Delete this entry?')),
                  content: Text('${Expense.kindLabel(x.kind)} · ${money(x.amount)}'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr(d, 'Cancel'))),
                    FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(tr(d, 'Delete'))),
                  ],
                ),
              );
              if (ok == true) await ref.read(expensesRepo).remove(x.id);
            },
          ),
        ]),
      ),
    );
  }

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: const _AddExpenseSheet(),
      ),
    );
  }

  static IconData _kindIcon(String k) => switch (k) {
        'vendor' => Icons.store_outlined,
        'rent' => Icons.home_outlined,
        'electricity' => Icons.bolt_outlined,
        'salary' => Icons.badge_outlined,
        _ => Icons.receipt_outlined,
      };

  static Color _kindColor(String k) => switch (k) {
        'salary' => AppColors.info,
        'rent' => AppColors.accent,
        'electricity' => AppColors.warning,
        'vendor' => AppColors.success,
        _ => AppColors.primary,
      };
}

class _AddExpenseSheet extends ConsumerStatefulWidget {
  const _AddExpenseSheet();
  @override
  ConsumerState<_AddExpenseSheet> createState() => _AddExpenseSheetState();
}

class _AddExpenseSheetState extends ConsumerState<_AddExpenseSheet> {
  String _kind = 'vendor';
  final _amount = TextEditingController();
  final _payee = TextEditingController();
  final _period = TextEditingController();
  final _bill = TextEditingController();
  final _note = TextEditingController();
  DateTime _date = DateTime.now();
  bool _busy = false;

  @override
  void dispose() {
    _amount.dispose();
    _payee.dispose();
    _period.dispose();
    _bill.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amt = num.tryParse(_amount.text.trim()) ?? 0;
    if (amt <= 0) {
      showSnack(context, tr(context, 'Enter an amount.'), error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(expensesRepo).add(
            kind: _kind,
            amount: amt,
            payee: _payee.text,
            period: _kind == 'salary' ? _period.text : null,
            billNo: _kind == 'vendor' ? _bill.text : null,
            note: _note.text,
            spentOn: _date,
          );
      if (mounted) {
        Navigator.pop(context);
        showSnack(context, tr(context, 'Saved'));
      }
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSalary = _kind == 'salary';
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.lg),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr(context, 'Add expense / salary'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
        const VGap(Gap.md),
        Wrap(spacing: Gap.sm, children: [
          for (final k in Expense.kinds)
            ChoiceChip(
              label: Text(tr(context, Expense.kindLabel(k))),
              selected: _kind == k,
              onSelected: (_) => setState(() => _kind = k),
            ),
        ]),
        const VGap(Gap.md),
        TextField(
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: tr(context, 'Amount (₹)'), border: const OutlineInputBorder()),
        ),
        const VGap(Gap.sm),
        TextField(
          controller: _payee,
          decoration: InputDecoration(
            labelText: isSalary ? tr(context, 'Manager name') : tr(context, 'Paid to (vendor / landlord)'),
            border: const OutlineInputBorder(),
          ),
        ),
        if (isSalary) ...[
          const VGap(Gap.sm),
          TextField(controller: _period, decoration: InputDecoration(labelText: tr(context, 'Salary month (e.g. December 2026)'), border: const OutlineInputBorder())),
        ],
        if (_kind == 'vendor') ...[
          const VGap(Gap.sm),
          TextField(controller: _bill, decoration: InputDecoration(labelText: tr(context, 'Bill number (optional)'), border: const OutlineInputBorder())),
        ],
        const VGap(Gap.sm),
        TextField(controller: _note, decoration: InputDecoration(labelText: tr(context, 'Note (optional)'), border: const OutlineInputBorder())),
        const VGap(Gap.sm),
        InkWell(
          onTap: () async {
            final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2020), lastDate: DateTime(2100));
            if (d != null) setState(() => _date = d);
          },
          child: InputDecorator(
            decoration: InputDecoration(labelText: tr(context, 'Date'), border: const OutlineInputBorder()),
            child: Text(dateOnly(_date)),
          ),
        ),
        const VGap(Gap.lg),
        GradientButton(label: tr(context, 'Save'), busy: _busy, onPressed: _busy ? null : _save),
      ]),
    );
  }
}
