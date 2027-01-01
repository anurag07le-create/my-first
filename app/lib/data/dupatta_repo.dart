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

  // ------------------------------- dying ---------------------------------
  Stream<List<DupattaDying>> watchDying() => sb
      .from('dupatta_dying')
      .stream(primaryKey: ['id'])
      .order('created_at', ascending: false)
      .map((rows) => rows.map(DupattaDying.fromMap).toList());

  String _d(DateTime d) => d.toIso8601String().split('T').first;

  /// Send dupatta pieces to a dyer (draws down raw stock in the balance).
  Future<void> createDying({
    required String dyer,
    String designNo = '',
    String colour = '',
    required int piecesSent,
    DateTime? dateOut,
    String? note,
  }) async {
    await sb.from('dupatta_dying').insert({
      'workshop_id': await _ws(),
      'dyer': dyer,
      'design_no': designNo,
      'colour': colour,
      'pieces_sent': piecesSent,
      'date_out': _d(dateOut ?? DateTime.now()),
      'note': note,
      'created_by': uid,
    });
  }

  Future<void> receiveDying(String id, int piecesReceived) => sb.from('dupatta_dying').update({
        'pieces_received': piecesReceived,
        'received_at': _d(DateTime.now()),
      }).eq('id', id);

  Future<void> deleteDying(String id) => sb.from('dupatta_dying').delete().eq('id', id);

  // ------------------------------- attach --------------------------------
  Stream<List<DupattaAttach>> watchAttach() => sb
      .from('dupatta_attach')
      .stream(primaryKey: ['id'])
      .order('created_at', ascending: false)
      .map((rows) => rows.map(DupattaAttach.fromMap).toList());

  /// Attach dyed dupattas to a shop challan (draws down the dyed balance).
  Future<void> createAttach({
    String? challanId,
    String? lotId,
    String designNo = '',
    required int pieces,
  }) async {
    await sb.from('dupatta_attach').insert({
      'workshop_id': await _ws(),
      'challan_id': challanId,
      'lot_id': lotId,
      'design_no': designNo,
      'pieces': pieces,
      'created_by': uid,
    });
  }

  Future<void> deleteAttach(String id) => sb.from('dupatta_attach').delete().eq('id', id);
}
