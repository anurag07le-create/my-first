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

  /// Create a handwork / add-on challan with its first jobber leg.
  Future<void> create({
    String? lotId,
    String? challanId,
    String designNo = '',
    required String jobber,
    String workType = '',
    required Map<String, int> given,
    num? rate,
    String? note,
    DateTime? dateOut,
  }) async {
    final out = _dateStr(dateOut ?? DateTime.now());
    final leg = {
      'jobber': jobber,
      'work_type': workType,
      'given': given,
      'received': <String, int>{},
      'rate': rate,
      'date_out': out,
      'received_at': null,
    };
    await sb.from('outside_work').insert({
      'workshop_id': await _ws(),
      'lot_id': lotId,
      'challan_id': challanId,
      'design_no': designNo,
      'party': jobber, // mirror leg 1 for back-compat
      'work_type': workType,
      'given': given,
      'rate': rate,
      'note': note,
      'date_out': out,
      'legs': [leg],
      'closed': false,
      'created_by': uid,
    });
  }

  /// Replace the legs chain; optionally mark the whole challan complete.
  Future<void> updateLegs(String id, List<Map<String, dynamic>> legs, {bool? closed}) async {
    final upd = <String, dynamic>{'legs': legs};
    if (closed != null) upd['closed'] = closed;
    await sb.from('outside_work').update(upd).eq('id', id);
  }

  Future<void> delete(String id) async {
    await sb.from('outside_work').delete().eq('id', id);
  }
}
