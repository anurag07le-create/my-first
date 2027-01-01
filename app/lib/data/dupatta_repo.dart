import '../core/supabase.dart';
import '../models/dupatta.dart';

class DupattaRepo {
  Future<String> _ws() async {
    final row = await sb.from('workshops').select('id').limit(1).maybeSingle();
    return (row?['id'] as String?) ?? '';
  }

  /// Live dupatta stock, newest first.
  Stream<List<DupattaStock>> watchStock() => sb
      .from('dupatta_stock')
      .stream(primaryKey: ['id'])
      .order('created_at', ascending: false)
      .map((rows) => rows.map(DupattaStock.fromMap).toList());

  Future<void> addStock({
    String designNo = '',
    String colour = '',
    required int pieces,
    String? note,
  }) async {
    await sb.from('dupatta_stock').insert({
      'workshop_id': await _ws(),
      'design_no': designNo,
      'colour': colour,
      'pieces': pieces,
      'note': note,
      'created_by': uid,
    });
  }

  Future<void> deleteStock(String id) => sb.from('dupatta_stock').delete().eq('id', id);
}
