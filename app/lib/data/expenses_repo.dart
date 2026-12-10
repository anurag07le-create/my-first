import '../core/supabase.dart';
import '../models/expense.dart';

String _d(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class ExpensesRepo {
  static String? _ws;
  Future<String> _workshopId() async {
    if (_ws != null) return _ws!;
    final row = await sb.from('workshops').select('id').limit(1).maybeSingle();
    final id = (row?['id'] as String?) ?? '';
    if (id.isNotEmpty) _ws = id;
    return id;
  }

  Stream<List<Expense>> watch() => sb
      .from('expenses')
      .stream(primaryKey: ['id'])
      .order('spent_on', ascending: false)
      .map((rows) => rows.map(Expense.fromMap).toList());

  Future<void> add({
    required String kind,
    required num amount,
    String? payee,
    String? workerId,
    String? period,
    String? note,
    String? billNo,
    DateTime? spentOn,
  }) async {
    await sb.from('expenses').insert({
      'workshop_id': await _workshopId(),
      'kind': kind,
      'amount': amount,
      if (payee != null && payee.isNotEmpty) 'payee': payee,
      if (workerId != null) 'worker_id': workerId,
      if (period != null && period.isNotEmpty) 'period': period,
      if (note != null && note.isNotEmpty) 'note': note,
      if (billNo != null && billNo.isNotEmpty) 'bill_no': billNo,
      'spent_on': _d(spentOn ?? DateTime.now()),
      'created_by': uid,
    });
  }

  Future<void> remove(String id) => sb.from('expenses').delete().eq('id', id);
}
