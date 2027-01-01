import 'enums.dart';

/// A reusable cutting style (applied to any fabric on a challan): a name with a
/// Top cut and a Bottom cut, in metres per piece.
class CutPattern {
  final String id;
  final String name;
  final num? topCut;
  final num? bottomCut;
  const CutPattern({required this.id, this.name = '', this.topCut, this.bottomCut});

  factory CutPattern.fromMap(Map<String, dynamic> m) => CutPattern(
        id: m['id'] as String,
        name: (m['name'] as String?) ?? '',
        topCut: m['top_cut'] == null ? null : asNum(m['top_cut']),
        bottomCut: m['bottom_cut'] == null ? null : asNum(m['bottom_cut']),
      );
}

/// Material / fabric type, grouped Top vs Bottom.
class FabricType {
  final String id;
  final String name;
  final String cat; // 'top' | 'bottom'
  final num? avgCut; // average cut, metres per piece (the "cut pattern")
  const FabricType({required this.id, required this.name, required this.cat, this.avgCut});

  bool get isTop => cat == 'top';
  String get catLabel => isTop ? 'Top' : 'Bottom';

  factory FabricType.fromMap(Map<String, dynamic> m) => FabricType(
        id: m['id'] as String,
        name: (m['name'] as String?) ?? '',
        cat: (m['cat'] as String?) ?? 'top',
        avgCut: m['avg_cut'] == null ? null : asNum(m['avg_cut']),
      );
}

/// A cutting master / jobber for the shop.
class RawJobber {
  final String id;
  final String name;
  final String? gst;
  final String? mobile;
  const RawJobber({required this.id, required this.name, this.gst, this.mobile});

  factory RawJobber.fromMap(Map<String, dynamic> m) => RawJobber(
        id: m['id'] as String,
        name: (m['name'] as String?) ?? '',
        gst: m['gst'] as String?,
        mobile: m['mobile'] as String?,
      );
}

/// A stock-inward receipt (one fabric type, one or more colour lots).
class RawInward {
  final String id;
  final DateTime? inwDate;
  final String? party;
  final String? partyChallanNo;
  final String? partyBillNo;
  final DateTime? billDate;
  final String? fabricTypeId;
  final String? photoUrl;
  final FabricType? fabric; // joined

  const RawInward({
    required this.id,
    this.inwDate,
    this.party,
    this.partyChallanNo,
    this.partyBillNo,
    this.billDate,
    this.fabricTypeId,
    this.photoUrl,
    this.fabric,
  });

  factory RawInward.fromMap(Map<String, dynamic> m) => RawInward(
        id: m['id'] as String,
        inwDate: asDate(m['inw_date']),
        party: m['party'] as String?,
        partyChallanNo: m['party_challan_no'] as String?,
        partyBillNo: m['party_bill_no'] as String?,
        billDate: asDate(m['bill_date']),
        fabricTypeId: m['fabric_type_id'] as String?,
        photoUrl: m['photo_url'] as String?,
        fabric: m['fabric'] is Map
            ? FabricType.fromMap(Map<String, dynamic>.from(m['fabric']))
            : null,
      );
}

/// One colour lot within an inward: the lumps (metres) received.
class RawLot {
  final String id;
  final String inwardId;
  final String colour;
  final num metres;
  final List<num> rolls;
  final RawInward? inward; // joined

  const RawLot({
    required this.id,
    required this.inwardId,
    this.colour = '',
    this.metres = 0,
    this.rolls = const [],
    this.inward,
  });

  factory RawLot.fromMap(Map<String, dynamic> m) => RawLot(
        id: m['id'] as String,
        inwardId: m['inward_id'] as String,
        colour: (m['colour'] as String?) ?? '',
        metres: asNum(m['metres']),
        rolls: (m['rolls'] is List)
            ? (m['rolls'] as List).map(asNum).toList()
            : const [],
        inward: m['inward'] is Map
            ? RawInward.fromMap(Map<String, dynamic>.from(m['inward']))
            : null,
      );

  FabricType? get fabric => inward?.fabric;
}

/// A stock challan: cloth handed to a jobber (or taken into the factory).
class RawChallan {
  final String id;
  final String? challanNo;
  final String? designNo;
  final DateTime? chDate;
  final DateTime? returnDate;
  final String jobType; // outside | factory
  final String? cuttingType;
  final String? jobberId;
  final num? topCut;
  final num? bottomCut;
  final String? astar;
  final String? lengthInch;
  final int? factoryLotNo;
  final DateTime? recvDate;
  final String? recvNote;
  final bool closed;
  final String? lotId; // Factory lot created from this challan
  final String? handworkId; // optional link to a standalone handwork challan
  final String? photoUrl; // challan photo (lot-photos bucket)
  final List<RawChallanLine> lines;
  final RawJobber? jobber; // joined

  const RawChallan({
    required this.id,
    this.challanNo,
    this.designNo,
    this.chDate,
    this.returnDate,
    this.jobType = 'outside',
    this.cuttingType,
    this.jobberId,
    this.topCut,
    this.bottomCut,
    this.astar,
    this.lengthInch,
    this.factoryLotNo,
    this.recvDate,
    this.recvNote,
    this.closed = false,
    this.lotId,
    this.handworkId,
    this.photoUrl,
    this.lines = const [],
    this.jobber,
  });

  bool get isFactory => jobType == 'factory';
  bool get received => recvDate != null;
  int get piecesSent => lines.fold(0, (a, l) => a + l.pieces);
  int get piecesReceived =>
      lines.fold(0, (a, l) => a + (l.recvSizes?.fold<int>(0, (x, y) => x + y) ?? 0));

  factory RawChallan.fromMap(Map<String, dynamic> m) => RawChallan(
        id: m['id'] as String,
        challanNo: m['challan_no'] as String?,
        designNo: m['design_no'] as String?,
        chDate: asDate(m['ch_date']),
        returnDate: asDate(m['return_date']),
        jobType: (m['job_type'] as String?) ?? 'outside',
        cuttingType: m['cutting_type'] as String?,
        jobberId: m['jobber_id'] as String?,
        topCut: m['top_cut'] == null ? null : asNum(m['top_cut']),
        bottomCut: m['bottom_cut'] == null ? null : asNum(m['bottom_cut']),
        astar: m['astar'] as String?,
        lengthInch: m['length_inch'] as String?,
        factoryLotNo: m['factory_lot_no'] == null ? null : asInt(m['factory_lot_no']),
        recvDate: asDate(m['recv_date']),
        recvNote: m['recv_note'] as String?,
        closed: (m['closed'] as bool?) ?? false,
        lotId: m['lot_id'] as String?,
        handworkId: m['handwork_id'] as String?,
        photoUrl: m['photo_url'] as String?,
        jobber: m['jobber'] is Map
            ? RawJobber.fromMap(Map<String, dynamic>.from(m['jobber']))
            : null,
        lines: (m['lines'] is List)
            ? (m['lines'] as List)
                .map((e) => RawChallanLine.fromMap(Map<String, dynamic>.from(e)))
                .toList()
            : const [],
      );
}

/// One colour line within a challan.
class RawChallanLine {
  final String id;
  final String challanId;
  final String? rawLotId;
  final String colour;
  final String cat; // top | bottom
  final num metresUsed;
  final num metresPerPiece;
  final List<int> sizes; // [M, L, XL, XXL] sent
  final int pieces;
  final num leftM;
  final List<int>? recvSizes; // received back

  const RawChallanLine({
    required this.id,
    required this.challanId,
    this.rawLotId,
    this.colour = '',
    this.cat = 'top',
    this.metresUsed = 0,
    this.metresPerPiece = 0,
    this.sizes = const [0, 0, 0, 0],
    this.pieces = 0,
    this.leftM = 0,
    this.recvSizes,
  });

  factory RawChallanLine.fromMap(Map<String, dynamic> m) => RawChallanLine(
        id: m['id'] as String,
        challanId: m['challan_id'] as String,
        rawLotId: m['raw_lot_id'] as String?,
        colour: (m['colour'] as String?) ?? '',
        cat: (m['cat'] as String?) ?? 'top',
        metresUsed: asNum(m['metres_used']),
        metresPerPiece: asNum(m['metres_per_piece']),
        sizes: _ints(m['sizes']),
        pieces: asInt(m['pieces']),
        leftM: asNum(m['left_m']),
        recvSizes: m['recv_sizes'] == null ? null : _ints(m['recv_sizes']),
      );
}

List<int> _ints(dynamic v) {
  if (v is List) {
    final l = v.map((e) => asInt(e)).toList();
    while (l.length < 4) {
      l.add(0);
    }
    return l;
  }
  return [0, 0, 0, 0];
}

class ShopSettings {
  final String firm;
  final String address;
  final String firmGst;
  final String firmMobile;
  final String terms;
  final int challanNext;
  const ShopSettings({
    this.firm = '',
    this.address = '',
    this.firmGst = '',
    this.firmMobile = '',
    this.terms = '',
    this.challanNext = 1,
  });

  factory ShopSettings.fromMap(Map<String, dynamic> m) => ShopSettings(
        firm: (m['firm'] as String?) ?? '',
        address: (m['address'] as String?) ?? '',
        firmGst: (m['firm_gst'] as String?) ?? '',
        firmMobile: (m['firm_mobile'] as String?) ?? '',
        terms: (m['terms'] as String?) ?? '',
        challanNext: m['challan_next'] == null ? 1 : asInt(m['challan_next']),
      );
}
