import 'dart:typed_data';
import '../core/supabase.dart';
import '../models/enums.dart';
import '../models/shop.dart';
import 'storage_repo.dart';

String _d(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// One colour line being handed out on a stock challan.
class RawLineDraft {
  final String? rawLotId;
  final String colour;
  final String cat; // top | bottom
  final num metresUsed;
  final num metresPerPiece;
  final List<int> sizes; // [M, L, XL, XXL]
  final int pieces;
  final num leftM;
  RawLineDraft({
    this.rawLotId,
    this.colour = '',
    this.cat = 'top',
    this.metresUsed = 0,
    this.metresPerPiece = 0,
    this.sizes = const [0, 0, 0, 0],
    this.pieces = 0,
    this.leftM = 0,
  });
}

class ShopRepo {
  static String? _ws;
  Future<String> workshopId() async {
    if (_ws != null) return _ws!;
    final row = await sb.from('workshops').select('id').limit(1).maybeSingle();
    final id = (row?['id'] as String?) ?? '';
    if (id.isNotEmpty) _ws = id;
    return id;
  }

  // ----------------------------- fabric types -----------------------------
  Stream<List<FabricType>> fabricTypes() => sb
      .from('fabric_types')
      .stream(primaryKey: ['id'])
      .order('name')
      .map((r) => r.map((e) => FabricType.fromMap(e)).toList());

  Future<void> addFabricType(String name, String cat) async {
    await sb.from('fabric_types').insert({
      'workshop_id': await workshopId(),
      'name': name.trim(),
      'cat': cat,
    });
  }

  Future<void> deleteFabricType(String id) =>
      sb.from('fabric_types').delete().eq('id', id);

  // ------------------------------- jobbers --------------------------------
  Stream<List<RawJobber>> jobbers() => sb
      .from('raw_jobbers')
      .stream(primaryKey: ['id'])
      .order('name')
      .map((r) => r.map((e) => RawJobber.fromMap(e)).toList());

  Future<RawJobber> addJobber(String name, {String? gst, String? mobile}) async {
    final row = await sb.from('raw_jobbers').insert({
      'workshop_id': await workshopId(),
      'name': name.trim(),
      if (gst != null && gst.isNotEmpty) 'gst': gst,
      if (mobile != null && mobile.isNotEmpty) 'mobile': mobile,
    }).select().single();
    return RawJobber.fromMap(row);
  }

  // ------------------------------ stock / lots ----------------------------
  /// All raw lots with their inward + fabric type (for stock & challans).
  Future<List<RawLot>> lots() async {
    final rows = await sb
        .from('raw_lots')
        .select('*, inward:raw_inward(*, fabric:fabric_types(*))')
        .order('created_at');
    return (rows as List)
        .map((e) => RawLot.fromMap(Map<String, dynamic>.from(e)))
        .toList();
  }

  /// All challan lines (used to compute each lot's remaining balance).
  Future<List<RawChallanLine>> allLines() async {
    final rows = await sb.from('raw_challan_line').select();
    return (rows as List)
        .map((e) => RawChallanLine.fromMap(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<List<RawChallan>> challans() async {
    final rows = await sb
        .from('raw_challan')
        .select('*, jobber:raw_jobbers(*), lines:raw_challan_line(*)')
        .order('created_at', ascending: false);
    return (rows as List)
        .map((e) => RawChallan.fromMap(Map<String, dynamic>.from(e)))
        .toList();
  }

  // ------------------------------ stock inward ----------------------------
  Future<void> createInward({
    required DateTime date,
    String? party,
    String? partyChallan,
    String? partyBill,
    DateTime? billDate,
    required String fabricTypeId,
    Uint8List? photo,
    required List<({String colour, List<num> rolls})> colours,
  }) async {
    final ws = await workshopId();
    String? photoUrl;
    if (photo != null) {
      final path = 'inward/${DateTime.now().millisecondsSinceEpoch}.jpg';
      photoUrl = await StorageRepo().upload('raw-photos', photo, path);
    }
    final inw = await sb.from('raw_inward').insert({
      'workshop_id': ws,
      'inw_date': _d(date),
      if (party != null && party.isNotEmpty) 'party': party,
      if (partyChallan != null && partyChallan.isNotEmpty) 'party_challan_no': partyChallan,
      if (partyBill != null && partyBill.isNotEmpty) 'party_bill_no': partyBill,
      if (billDate != null) 'bill_date': _d(billDate),
      'fabric_type_id': fabricTypeId,
      if (photoUrl != null) 'photo_url': photoUrl,
      'created_by': uid,
    }).select('id').single();
    final inwId = inw['id'] as String;
    final rows = colours.where((c) => c.rolls.isNotEmpty).map((c) {
      return {
        'inward_id': inwId,
        'workshop_id': ws,
        'colour': c.colour,
        'metres': c.rolls.fold<num>(0, (a, b) => a + b),
        'rolls': c.rolls,
      };
    }).toList();
    if (rows.isNotEmpty) await sb.from('raw_lots').insert(rows);
  }

  // ------------------------------ stock challan ---------------------------
  Future<void> createChallan({
    String? challanNo,
    String? designNo,
    required DateTime date,
    DateTime? returnDate,
    required String jobType, // outside | factory
    String? cuttingType,
    String? jobberId,
    num? topCut,
    num? bottomCut,
    String? astar,
    String? lengthInch,
    required List<RawLineDraft> lines,
  }) async {
    final ws = await workshopId();
    int? factoryLot;
    if (jobType == 'factory') factoryLot = await _nextFactoryLot(ws);
    final ch = await sb.from('raw_challan').insert({
      'workshop_id': ws,
      if (challanNo != null && challanNo.isNotEmpty) 'challan_no': challanNo,
      if (designNo != null && designNo.isNotEmpty) 'design_no': designNo,
      'ch_date': _d(date),
      if (returnDate != null) 'return_date': _d(returnDate),
      'job_type': jobType,
      if (cuttingType != null && cuttingType.isNotEmpty) 'cutting_type': cuttingType,
      if (jobberId != null) 'jobber_id': jobberId,
      if (topCut != null) 'top_cut': topCut,
      if (bottomCut != null) 'bottom_cut': bottomCut,
      if (astar != null && astar.isNotEmpty) 'astar': astar,
      if (lengthInch != null && lengthInch.isNotEmpty) 'length_inch': lengthInch,
      if (factoryLot != null) 'factory_lot_no': factoryLot,
      'created_by': uid,
    }).select('id').single();
    final chId = ch['id'] as String;
    final rows = lines.map((l) {
      return {
        'challan_id': chId,
        'raw_lot_id': l.rawLotId,
        'workshop_id': ws,
        'colour': l.colour,
        'cat': l.cat,
        'metres_used': l.metresUsed,
        'metres_per_piece': l.metresPerPiece,
        'sizes': l.sizes,
        'pieces': l.pieces,
        'left_m': l.leftM,
      };
    }).toList();
    if (rows.isNotEmpty) await sb.from('raw_challan_line').insert(rows);
  }

  Future<int> _nextFactoryLot(String ws) async {
    final rows = await sb
        .from('raw_challan')
        .select('factory_lot_no')
        .eq('workshop_id', ws)
        .not('factory_lot_no', 'is', null)
        .order('factory_lot_no', ascending: false)
        .limit(1);
    final list = rows as List;
    if (list.isEmpty) return 1;
    return asInt(list.first['factory_lot_no']) + 1;
  }

  /// Record goods received back from a jobber (per-line sizes) → factory lot.
  Future<void> receiveGoods(
      String challanId, Map<String, List<int>> recv, DateTime date, String? note) async {
    final ws = await workshopId();
    final ch =
        await sb.from('raw_challan').select('factory_lot_no').eq('id', challanId).single();
    int? lot = ch['factory_lot_no'] == null ? null : asInt(ch['factory_lot_no']);
    lot ??= await _nextFactoryLot(ws);
    await sb.from('raw_challan').update({
      'recv_date': _d(date),
      if (note != null && note.isNotEmpty) 'recv_note': note,
      'factory_lot_no': lot,
    }).eq('id', challanId);
    for (final e in recv.entries) {
      await sb.from('raw_challan_line').update({'recv_sizes': e.value}).eq('id', e.key);
    }
  }

  // ------------------------------- settings -------------------------------
  Future<ShopSettings> settings() async {
    final ws = await workshopId();
    final row = await sb.from('shop_settings').select().eq('workshop_id', ws).maybeSingle();
    return row == null ? const ShopSettings() : ShopSettings.fromMap(row);
  }

  Future<void> saveSettings(ShopSettings s) async {
    await sb.from('shop_settings').upsert({
      'workshop_id': await workshopId(),
      'firm': s.firm,
      'address': s.address,
      'firm_gst': s.firmGst,
      'firm_mobile': s.firmMobile,
      'terms': s.terms,
    });
  }
}
