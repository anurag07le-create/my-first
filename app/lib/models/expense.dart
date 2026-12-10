import 'enums.dart';

/// A money-out record: a general expense, or a manager salary (kind = 'salary').
class Expense {
  final String id;
  final String kind; // vendor | rent | electricity | salary | other
  final num amount;
  final String? payee; // vendor / landlord / manager name
  final String? workerId; // salary: linked person (optional)
  final String? period; // salary month, e.g. 2026-12
  final String? note;
  final String? billNo;
  final DateTime? spentOn;

  const Expense({
    required this.id,
    this.kind = 'other',
    this.amount = 0,
    this.payee,
    this.workerId,
    this.period,
    this.note,
    this.billNo,
    this.spentOn,
  });

  bool get isSalary => kind == 'salary';

  static const kinds = ['vendor', 'rent', 'electricity', 'salary', 'other'];

  static String kindLabel(String k) => switch (k) {
        'vendor' => "Vendor bill",
        'rent' => 'Rent',
        'electricity' => 'Light / Electricity',
        'salary' => 'Manager salary',
        _ => 'Other',
      };

  String get kindLabelText => kindLabel(kind);

  factory Expense.fromMap(Map<String, dynamic> m) => Expense(
        id: m['id'] as String,
        kind: (m['kind'] as String?) ?? 'other',
        amount: asNum(m['amount']),
        payee: m['payee'] as String?,
        workerId: m['worker_id'] as String?,
        period: m['period'] as String?,
        note: m['note'] as String?,
        billNo: m['bill_no'] as String?,
        spentOn: asDate(m['spent_on']),
      );
}
