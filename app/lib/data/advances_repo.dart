import '../core/supabase.dart';
import '../models/advance.dart';

class AdvancesRepo {
  Future<String> _ws() async =>
      (await sb.from('workshops').select('id').limit(1).maybeSingle())?['id'] as String? ?? '';

  Stream<List<Advance>> watch() => sb
      .from('advances')
      .stream(primaryKey: ['id'])
      .order('created_at', ascending: false)
      .map((rows) => rows.map(Advance.fromMap).toList());

  Future<void> give(String workerId, num amount, String? note) => _add(workerId, amount, 'given', note);
  Future<void> repay(String workerId, num amount, String? note) => _add(workerId, amount, 'repaid', note);

  Future<void> _add(String workerId, num amount, String kind, String? note) async {
    await sb.from('advances').insert({
      'workshop_id': await _ws(),
      'worker_id': workerId,
      'amount': amount,
      'kind': kind,
      'note': note,
      'created_by': uid,
    });
  }
}
