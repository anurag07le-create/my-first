import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../core/supabase.dart';
import '../models/enums.dart';
import '../models/shop.dart';
import 'storage_repo.dart';

String _d(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String _now() => DateTime.now().toUtc().toIso8601String();

/// Oldest `deleted_at` that can still be restored.
String _restoreCutoff() => DateTime.now().toUtc().subtract(const Duration(days: 7)).toIso8601String();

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

/// One fabric within a stock-inward receipt (a receipt can carry Top + Bottom).
class InwardBlock {
  final String fabricTypeId;
  final List<({String colour, List<num> rolls})> colours;
  const InwardBlock({required this.fabricTypeId, required this.colours});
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

  Future<void> addFabricType(String name, String cat, {num? avgCut}) async {
    await sb.from('fabric_types').insert({
      'workshop_id': await workshopId(),
      'name': name.trim(),
      'cat': cat,
      'avg_cut': avgCut,
    });
  }

  /// Set the average cut (m/pc) for an existing fabric type.
  Future<void> setFabricAvgCut(String id, num? avgCut) =>
      sb.from('fabric_types').update({'avg_cut': avgCut}).eq('id', id);

  Future<void> deleteFabricType(String id) =>
      sb.from('fabric_types').delete().eq('id', id);

  // ---------------------------- cut patterns ------------------------------
  Stream<List<CutPattern>> cutPatterns() => sb
      .from('cut_patterns')
      .stream(primaryKey: ['id'])
      .order('name')
      .map((r) => r.map((e) => CutPattern.fromMap(e)).toList());

  Future<void> addCutPattern(String name, {num? topCut, num? bottomCut}) async {
    await sb.from('cut_patterns').insert({
      'workshop_id': await workshopId(),
      'name': name.trim(),
      'top_cut': topCut,
      'bottom_cut': bottomCut,
    });
  }

  Future<void> deleteCutPattern(String id) =>
      sb.from('cut_patterns').delete().eq('id', id);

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
        .filter('deleted_at', 'is', null)
        .order('created_at');
    return (rows as List)
        .map((e) => RawLot.fromMap(Map<String, dynamic>.from(e)))
        .toList();
  }

  /// All challan lines (used to compute each lot's remaining balance).
  Future<List<RawChallanLine>> allLines() async {
    final rows = await sb.from('raw_challan_line').select().filter('deleted_at', 'is', null);
    return (rows as List)
        .map((e) => RawChallanLine.fromMap(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<List<RawChallan>> challans() async {
    final rows = await sb
        .from('raw_challan')
        .select('*, jobber:raw_jobbers(*), lines:raw_challan_line(*)')
        .filter('deleted_at', 'is', null)
        .filter('lines.deleted_at', 'is', null)
        .order('created_at', ascending: false);
    return (rows as List)
        .map((e) => RawChallan.fromMap(Map<String, dynamic>.from(e)))
        .toList();
  }

  // ---------------------------- recently deleted --------------------------
  /// Inwards deleted in the last 7 days (newest first), with their colour lots.
  Future<List<({RawInward inward, List<RawLot> lots})>> deletedInwards() async {
    final rows = await sb
        .from('raw_inward')
        .select('*, fabric:fabric_types(*), lots:raw_lots(*)')
        .gte('deleted_at', _restoreCutoff())
        .order('deleted_at', ascending: false);
    return (rows as List).map((e) {
      final m = Map<String, dynamic>.from(e);
      return (
        inward: RawInward.fromMap(m),
        lots: (m['lots'] as List? ?? const [])
            .map((l) => RawLot.fromMap(Map<String, dynamic>.from(l)))
            .toList(),
      );
    }).toList();
  }

  /// Outside challans deleted in the last 7 days (newest first).
  Future<List<RawChallan>> deletedChallans() async {
    final rows = await sb
        .from('raw_challan')
        .select('*, jobber:raw_jobbers(*), lines:raw_challan_line(*)')
        .eq('job_type', 'outside')
        .gte('deleted_at', _restoreCutoff())
        .order('deleted_at', ascending: false);
    return (rows as List)
        .map((e) => RawChallan.fromMap(Map<String, dynamic>.from(e)))
        .toList();
  }

  // ------------------------------ stock inward ----------------------------
  /// Record a stock-inward receipt. One receipt can carry several fabrics (e.g.
  /// Top AND Bottom together): each [InwardBlock] becomes its own raw_inward row
  /// sharing the same party / bill / date / photo.
  Future<void> createInward({
    required DateTime date,
    String? party,
    String? partyChallan,
    String? partyBill,
    DateTime? billDate,
    Uint8List? photo,
    required List<InwardBlock> blocks,
  }) async {
    final ws = await workshopId();
    String? photoUrl;
    if (photo != null) {
      final path = 'inward/${DateTime.now().millisecondsSinceEpoch}.jpg';
      photoUrl = await StorageRepo().upload('raw-photos', photo, path);
    }
    for (final b in blocks) {
      final colours = b.colours.where((c) => c.rolls.isNotEmpty).toList();
      if (colours.isEmpty) continue;
      final inw = await sb.from('raw_inward').insert({
        'workshop_id': ws,
        'inw_date': _d(date),
        if (party != null && party.isNotEmpty) 'party': party,
        if (partyChallan != null && partyChallan.isNotEmpty) 'party_challan_no': partyChallan,
        if (partyBill != null && partyBill.isNotEmpty) 'party_bill_no': partyBill,
        if (billDate != null) 'bill_date': _d(billDate),
        'fabric_type_id': b.fabricTypeId,
        if (photoUrl != null) 'photo_url': photoUrl,
        'created_by': uid,
      }).select('id').single();
      final inwId = inw['id'] as String;
      final rows = colours.map((c) {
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
    Uint8List? challanPhoto, // optional; shown on the challan/PDF, and (Factory) on the lot once sent
    bool sampleRequired = false, // Factory: hold the lot in cutting until sample approved
    String? handworkId, // optional link to a standalone handwork challan
    required List<RawLineDraft> lines,
  }) async {
    final ws = await workshopId();
    // Challan number is auto-assigned from the configurable series (Shop settings).
    final chNo = (challanNo != null && challanNo.isNotEmpty)
        ? challanNo
        : '${await sb.rpc('next_challan_no', params: {'p_ws': ws})}';
    final isFactory = jobType == 'factory';
    int? factoryLot;
    if (isFactory) factoryLot = await _nextFactoryLot(ws);
    String? photoPath;
    if (challanPhoto != null) {
      photoPath = await StorageRepo()
          .upload(StorageRepo.lotBucket, challanPhoto, 'challan/${DateTime.now().millisecondsSinceEpoch}.jpg');
    }
    final ch = await sb.from('raw_challan').insert({
      'workshop_id': ws,
      'challan_no': chNo,
      if (photoPath != null) 'photo_url': photoPath,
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
      if (isFactory) 'sample_required': sampleRequired,
      if (handworkId != null) 'handwork_id': handworkId,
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
    // A Factory challan creates NO lot here: it waits (lot_id null) until an
    // admin sends it to the factory — see [sendToFactory].
  }

  /// Admin step: push a saved Factory challan into production. Creates the lot
  /// from the challan's lines with the chosen cutting master and rate patterns,
  /// then links it. The challan stays OPEN until that lot is completed — a DB
  /// trigger then closes it.
  Future<void> sendToFactory(
    String challanId, {
    required String masterId,
    String? patternTop,
    String? patternPant,
  }) async {
    final ws = await workshopId();
    final ch = await sb
        .from('raw_challan')
        .select('job_type, lot_id, design_no, challan_no, photo_url, sample_required')
        .eq('id', challanId)
        .single();
    // Any unassigned challan may be sent to the factory (an add-on assignment).
    if (ch['job_type'] == 'outside') throw Exception('This is an outside-work challan.');
    if (ch['lot_id'] != null) throw Exception('This challan has already been sent to the factory.');

    final rows = await sb
        .from('raw_challan_line')
        .select()
        .eq('challan_id', challanId)
        .filter('deleted_at', 'is', null)
        .order('created_at', ascending: true);
    final saved = (rows as List)
        .map((e) => RawChallanLine.fromMap(Map<String, dynamic>.from(e)))
        .toList();
    if (saved.isEmpty) throw Exception('A challan needs at least one cloth line.');
    // Tops first, then bottoms — the order the challan form builds them in.
    final lines = [
      for (final l in [...saved.where((l) => l.cat != 'bottom'), ...saved.where((l) => l.cat == 'bottom')])
        RawLineDraft(
          rawLotId: l.rawLotId,
          colour: l.colour,
          cat: l.cat,
          metresUsed: l.metresUsed,
          metresPerPiece: l.metresPerPiece,
          sizes: l.sizes,
          pieces: l.pieces,
          leftM: l.leftM,
        ),
    ];

    final lotId = await _createFactoryLot(ws,
        designNo: ch['design_no'] as String?,
        challanNo: ch['challan_no'] as String?,
        lines: lines,
        photoUrl: (ch['photo_url'] as String?) ?? '',
        sampleRequired: (ch['sample_required'] as bool?) ?? false,
        masterId: masterId,
        patternTop: patternTop,
        patternPant: patternPant);
    if (lotId == null) throw Exception('Could not create the factory lot. Please try again.');
    await sb.from('raw_challan').update({'lot_id': lotId, 'job_type': 'factory'}).eq('id', challanId);
  }

  /// Soft-delete a stock-inward receipt and its colour lots (restorable for
  /// 7 days). Admin / Shop manager only in the UI.
  Future<void> deleteInward(String inwardId) => _stampInward(inwardId, _now());

  Future<void> restoreInward(String inwardId) => _stampInward(inwardId, null);

  Future<void> _stampInward(String inwardId, String? deletedAt) async {
    await sb.from('raw_inward').update({'deleted_at': deletedAt}).eq('id', inwardId);
    await sb.from('raw_lots').update({'deleted_at': deletedAt}).eq('inward_id', inwardId);
  }

  /// Edit a stock challan's header details (admin-only in the UI). Cloth lines
  /// are left unchanged.
  Future<void> updateChallan(
    String id, {
    String? challanNo,
    String? designNo,
    required DateTime date,
    DateTime? returnDate,
    String? jobberId,
    String? lengthInch,
    String? astar,
  }) async {
    await sb.from('raw_challan').update({
      'challan_no': (challanNo ?? '').trim().isEmpty ? null : challanNo!.trim(),
      'design_no': (designNo ?? '').trim().isEmpty ? null : designNo!.trim(),
      'ch_date': _d(date),
      'return_date': returnDate == null ? null : _d(returnDate),
      'jobber_id': jobberId,
      'length_inch': (lengthInch ?? '').trim().isEmpty ? null : lengthInch!.trim(),
      'astar': (astar ?? '').trim().isEmpty ? null : astar!.trim(),
    }).eq('id', id);
  }

  /// Soft-delete a stock challan and its lines (restorable for 7 days). Offered
  /// in the UI for outside challans only, to admin / Shop manager.
  Future<void> deleteChallan(String id) => _stampChallan(id, _now());

  Future<void> restoreChallan(String id) => _stampChallan(id, null);

  Future<void> _stampChallan(String id, String? deletedAt) async {
    await sb.from('raw_challan').update({'deleted_at': deletedAt}).eq('id', id);
    await sb.from('raw_challan_line').update({'deleted_at': deletedAt}).eq('challan_id', id);
  }

  /// Edit a stock-inward receipt's header details (admin-only in the UI).
  Future<void> updateInward(
    String inwardId, {
    required DateTime date,
    String? party,
    String? partyChallan,
    String? partyBill,
    DateTime? billDate,
  }) async {
    await sb.from('raw_inward').update({
      'inw_date': _d(date),
      'party': (party ?? '').trim().isEmpty ? null : party!.trim(),
      'party_challan_no': (partyChallan ?? '').trim().isEmpty ? null : partyChallan!.trim(),
      'party_bill_no': (partyBill ?? '').trim().isEmpty ? null : partyBill!.trim(),
      'bill_date': billDate == null ? null : _d(billDate),
    }).eq('id', inwardId);
  }

  /// Attach or change the picture on an existing stock inward (add it later).
  Future<void> setInwardPhoto(String inwardId, Uint8List bytes) async {
    final path = await StorageRepo()
        .upload('raw-photos', bytes, 'inward/$inwardId-${DateTime.now().millisecondsSinceEpoch}.jpg');
    await sb.from('raw_inward').update({'photo_url': path}).eq('id', inwardId);
  }

  /// Create a Factory-side lot (lots + groups + lines) from challan lines so the
  /// cloth enters the stitching workflow without re-entry. Returns the lot id.
  Future<String?> _createFactoryLot(String ws,
      {String? designNo, String? challanNo, required List<RawLineDraft> lines, String photoUrl = '', bool sampleRequired = false,
      String? masterId, String? patternTop, String? patternPant}) async {
    final colours = <String>[];
    for (final l in lines) {
      if (l.colour.isNotEmpty && !colours.contains(l.colour)) colours.add(l.colour);
    }
    final cno = (challanNo == null || challanNo.isEmpty) ? 'SH' : challanNo;
    final dno = (designNo == null || designNo.isEmpty) ? cno : designNo;

    // Copy each chosen pattern's rates (mirrors LotsRepo._applyPatternRates) BEFORE
    // the insert, so they go in with the lot.
    final rates = <String, num>{};
    Future<void> addRates(String? pid, String garment) async {
      if (pid == null) return;
      final row = await sb.from('patterns').select('rates').eq('id', pid).maybeSingle();
      final r = asRates(row?['rates']);
      for (final dept in ['cut', 'stitch', 'trim', 'iron']) {
        final v = r['${dept}_$garment'];
        if (v != null && v > 0) rates['${dept}_$garment'] = v;
      }
    }

    await addRates(patternTop, 'top');
    await addRates(patternPant, 'pant');

    Map<String, dynamic>? lotRow;
    for (var attempt = 0; attempt < 25; attempt++) {
      final suffix = attempt == 0 ? '' : '-S$attempt';
      try {
        lotRow = await sb.from('lots').insert({
          'workshop_id': ws,
          'challan_no': 'SH-$cno$suffix',
          'design_no': '$dno$suffix',
          'colours': colours,
          'photo_url': photoUrl,
          'sample_required': sampleRequired,
          'sample_status': sampleRequired ? 'pending' : 'none',
          if (masterId != null) 'master_id': masterId,
          if (patternTop != null) 'pattern_top': patternTop,
          if (patternPant != null) 'pattern_pant': patternPant,
          if (rates.isNotEmpty) 'rates': rates,
        }).select().single();
        break;
      } on PostgrestException catch (e) {
        if (e.code == '23505') continue; // duplicate challan/design — try a suffix
        rethrow;
      }
    }
    if (lotRow == null) return null;
    final lotId = lotRow['id'] as String;
    await _insertLotGroups(lotId, lines);
    return lotId;
  }

  /// True when any lot_line of this lot has moved past stage 0 (production started).
  Future<bool> lotInProduction(String lotId) async {
    final rows = await sb.from('lot_lines').select('id').eq('lot_id', lotId).gt('stage', 0).limit(1);
    return (rows as List).isNotEmpty;
  }

  /// Replace a challan's cloth lines (admin edit). New rows are inserted first and
  /// the old ones removed afterwards so a failure never leaves the challan empty.
  /// For a Factory challan the linked lot (groups + lines) is rebuilt to match —
  /// refused if production on that lot has already started.
  Future<void> updateChallanLines(String challanId, List<RawLineDraft> lines) async {
    if (lines.isEmpty) throw Exception('A challan needs at least one cloth line.');
    final ws = await workshopId();
    final ch = await sb
        .from('raw_challan')
        .select('job_type, lot_id, recv_date, lines:raw_challan_line(id)')
        .eq('id', challanId)
        .single();
    final lotId = ch['lot_id'] as String?;
    final isFactory = ch['job_type'] == 'factory';
    if (isFactory && lotId != null && await lotInProduction(lotId)) {
      throw Exception("Lot already in production — cloth can't be changed.");
    }
    if (!isFactory && ch['recv_date'] != null) {
      throw Exception("Goods already received — cloth can't be changed.");
    }
    final oldIds = [for (final l in (ch['lines'] as List? ?? const [])) l['id'] as String];
    final rows = lines
        .map((l) => {
              'challan_id': challanId,
              'raw_lot_id': l.rawLotId,
              'workshop_id': ws,
              'colour': l.colour,
              'cat': l.cat,
              'metres_used': l.metresUsed,
              'metres_per_piece': l.metresPerPiece,
              'sizes': l.sizes,
              'pieces': l.pieces,
              'left_m': l.leftM,
            })
        .toList();
    await sb.from('raw_challan_line').insert(rows);
    for (final id in oldIds) {
      await sb.from('raw_challan_line').delete().eq('id', id);
    }
    // Keep top_cut / bottom_cut on the challan in step with the lines.
    num? topCut, bottomCut;
    for (final l in lines) {
      if (l.cat == 'bottom') {
        bottomCut ??= l.metresPerPiece;
      } else {
        topCut ??= l.metresPerPiece;
      }
    }
    await sb.from('raw_challan').update({'top_cut': topCut, 'bottom_cut': bottomCut}).eq('id', challanId);

    if (isFactory && lotId != null) {
      await sb.from('lot_lines').delete().eq('lot_id', lotId);
      await sb.from('lot_groups').delete().eq('lot_id', lotId);
      final colours = <String>[];
      for (final l in lines) {
        if (l.colour.isNotEmpty && !colours.contains(l.colour)) colours.add(l.colour);
      }
      await sb.from('lots').update({'colours': colours}).eq('id', lotId);
      await _insertLotGroups(lotId, lines);
    }
  }

  Future<void> _insertLotGroups(String lotId, List<RawLineDraft> lines) async {
    const sizeLabels = ['M', 'L', 'XL', 'XXL'];
    final groupByKey = <String, String>{};
    var gi = 0, lineIdx = 0;
    for (final l in lines) {
      final key = '${l.colour}|${l.cat}';
      var groupId = groupByKey[key];
      if (groupId == null) {
        final g = await sb.from('lot_groups').insert({
          'lot_id': lotId,
          'idx': gi++,
          'colour': l.colour,
          'type': l.cat == 'bottom' ? 'pant' : 'top',
        }).select('id').single();
        groupId = g['id'] as String;
        groupByKey[key] = groupId;
      }
      final lineRows = <Map<String, dynamic>>[];
      for (var i = 0; i < 4; i++) {
        if (l.sizes[i] > 0) {
          lineRows.add({'lot_id': lotId, 'group_id': groupId, 'idx': lineIdx++, 'size': sizeLabels[i], 'qty': l.sizes[i], 'stage': 0});
        }
      }
      if (lineRows.isNotEmpty) await sb.from('lot_lines').insert(lineRows);
    }
  }

  // Deliberately counts soft-deleted challans too, so restoring one can never
  // bring back an already re-used factory lot number.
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

  /// Record goods received back from a jobber (per-line sizes). The challan is
  /// closed ONLY when the full sent quantity has come back; a partial receipt
  /// leaves it Open so more can be received later.
  Future<void> receiveGoods(
      String challanId, Map<String, List<int>> recv, DateTime date, String? note) async {
    final ws = await workshopId();
    final ch = await sb
        .from('raw_challan')
        .select('factory_lot_no, lines:raw_challan_line(sizes)')
        .eq('id', challanId)
        .filter('lines.deleted_at', 'is', null)
        .single();
    int? lot = ch['factory_lot_no'] == null ? null : asInt(ch['factory_lot_no']);
    lot ??= await _nextFactoryLot(ws);
    // sent vs received totals → only a complete receipt closes the challan.
    num sent = 0;
    for (final l in (ch['lines'] as List? ?? const [])) {
      for (final v in (l['sizes'] as List? ?? const [])) {
        sent += asNum(v);
      }
    }
    num got = 0;
    for (final e in recv.entries) {
      got += e.value.fold<int>(0, (a, b) => a + b);
    }
    final complete = sent > 0 && got >= sent;
    await sb.from('raw_challan').update({
      'recv_date': _d(date),
      if (note != null && note.isNotEmpty) 'recv_note': note,
      'factory_lot_no': lot,
      'closed': complete, // full quantity back → closed; partial → stays Open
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
      'challan_next': s.challanNext,
    });
  }
}
