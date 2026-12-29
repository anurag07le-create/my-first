import '../core/supabase.dart';
import '../models/outside_work.dart';

String _dateStr(DateTime d) => d.toIso8601String().split('T').first;

class OutsideWorkRepo {
  Future<String> _ws() async {
    final row = await sb.from('workshops').select('id').limit(1).maybeSingle();
    return (row?['id'] as String?) ?? '';
  }

  /// Live list of ALL handwork challans, newest first (standalone module).
  Stream<List<OutsideWork>> watchAll() => sb
      .from('outside_work')
      .stream(primaryKey: ['id'])
      .order('created_at', ascending: false)
      .map((rows) => rows.map(OutsideWork.fromMap).toList());

  /// Live outside-work challans for one lot, newest first.
  Stream<List<OutsideWork>> watchForLot(String lotId) => sb
      .from('outside_work')
      .stream(primaryKey: ['id'])
      .eq('lot_id', lotId)
      .order('created_at', ascending: false)
      .map((rows) => rows.map(OutsideWork.fromMap).toList());

  /// One-shot fetch for a lot (used by the PDF builder).
  Future<List<OutsideWork>> forLot(String lotId) async {
    final rows = await sb
        .from('outside_work')
        .select()
        .eq('lot_id', lotId)
        .order('created_at', ascending: false);
    return (rows as List).map((e) => OutsideWork.fromMap(e)).toList();
  }

  Future<void> create({
    String? lotId,
    String designNo = '',
    required String party,
    String workType = '',
    required Map<String, int> given,
    num? rate,
    String? note,
    DateTime? dateOut,
  }) async {
    await sb.from('outside_work').insert({
      'workshop_id': await _ws(),
      'lot_id': lotId,
      'design_no': designNo,
      'party': party,
      'work_type': workType,
      'given': given,
      'rate': rate,
      'note': note,
      'date_out': _dateStr(dateOut ?? DateTime.now()),
      'created_by': uid,
    });
  }

  /// Record the pieces returned (per colour) and stamp the received date.
  Future<void> receiveBack(String id, Map<String, int> received) async {
    await sb.from('outside_work').update({
      'received': received,
      'received_at': _dateStr(DateTime.now()),
    }).eq('id', id);
  }

  Future<void> delete(String id) async {
    await sb.from('outside_work').delete().eq('id', id);
  }
}
