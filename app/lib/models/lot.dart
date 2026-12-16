import 'enums.dart';

class Lot {
  final String id;
  final String workshopId;
  final int lotNo;
  final String challanNo;
  final String designNo;
  final String? masterId;
  final List<String> colours;
  final String photoUrl; // required
  final String? patternTop;
  final String? patternPant;
  final Map<String, num> rates;
  final String? invoiceNo;
  final DateTime? invoicedAt;
  final DateTime? closedAt;
  final DateTime? createdAt;
  // sample approval (patch-030): a lot may need a cutting sample approved before
  // it can enter stitching. status: none | pending | approved.
  final bool sampleRequired;
  final String sampleStatus;
  final String? samplePhotoUrl;
  final DateTime? sampleAt;
  final String? sampleNote; // approver's remark when sent back

  const Lot({
    required this.id,
    required this.workshopId,
    required this.lotNo,
    required this.challanNo,
    required this.designNo,
    this.masterId,
    this.colours = const [],
    required this.photoUrl,
    this.patternTop,
    this.patternPant,
    this.rates = const {},
    this.invoiceNo,
    this.invoicedAt,
    this.closedAt,
    this.createdAt,
    this.sampleRequired = false,
    this.sampleStatus = 'none',
    this.samplePhotoUrl,
    this.sampleAt,
    this.sampleNote,
  });

  bool get isClosed => closedAt != null;

  /// True when this lot is held in cutting waiting for sample approval.
  bool get sampleBlocked => sampleRequired && sampleStatus != 'approved';
  bool get sampleApproved => sampleStatus == 'approved';

  factory Lot.fromMap(Map<String, dynamic> m) => Lot(
        id: m['id'] as String,
        workshopId: m['workshop_id'] as String,
        lotNo: asInt(m['lot_no']),
        challanNo: (m['challan_no'] as String?) ?? '',
        designNo: (m['design_no'] as String?) ?? '',
        masterId: m['master_id'] as String?,
        colours: asStringList(m['colours']),
        photoUrl: (m['photo_url'] as String?) ?? '',
        patternTop: m['pattern_top'] as String?,
        patternPant: m['pattern_pant'] as String?,
        rates: asRates(m['rates']),
        invoiceNo: m['invoice_no'] as String?,
        invoicedAt: asDate(m['invoiced_at']),
        closedAt: asDate(m['closed_at']),
        createdAt: asDate(m['created_at']),
        sampleRequired: (m['sample_required'] as bool?) ?? false,
        sampleStatus: (m['sample_status'] as String?) ?? 'none',
        samplePhotoUrl: m['sample_photo_url'] as String?,
        sampleAt: asDate(m['sample_at']),
        sampleNote: m['sample_note'] as String?,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'workshop_id': workshopId,
        'lot_no': lotNo,
        'challan_no': challanNo,
        'design_no': designNo,
        'master_id': masterId,
        'colours': colours,
        'photo_url': photoUrl,
        'pattern_top': patternTop,
        'pattern_pant': patternPant,
        'rates': rates,
        'invoice_no': invoiceNo,
      };
}

class LotGroup {
  final String id;
  final String lotId;
  final int idx;
  final String colour;
  final GarmentType type;
  const LotGroup({
    required this.id,
    required this.lotId,
    required this.idx,
    required this.colour,
    required this.type,
  });

  factory LotGroup.fromMap(Map<String, dynamic> m) => LotGroup(
        id: m['id'] as String,
        lotId: m['lot_id'] as String,
        idx: asInt(m['idx']),
        colour: (m['colour'] as String?) ?? '',
        type: GarmentType.fromDb(m['type'] as String?),
      );
}

class LotLine {
  final String id;
  final String lotId;
  final String groupId;
  final int idx;
  final String size;
  final int qty;
  final int stage;
  final String? jobberId;
  final String? qcBy;
  final String? trimmerId;
  final String? packerId;
  final int? recvStitch;
  final String? reasonStitch;
  final int? recvTrim;
  final String? reasonTrim;
  final int? recvIron;
  final String? reasonIron;
  final Map<String, dynamic> ts;
  final Map<String, dynamic> photos; // stage -> storage path of attached work photo
  final int? pendingQty; // a submission awaiting admin approval at this stage
  final String? pendingReason;
  final String? pendingPhoto;
  final DateTime? pendingAt;

  const LotLine({
    required this.id,
    required this.lotId,
    required this.groupId,
    required this.idx,
    required this.size,
    required this.qty,
    this.stage = 0,
    this.jobberId,
    this.qcBy,
    this.trimmerId,
    this.packerId,
    this.recvStitch,
    this.reasonStitch,
    this.recvTrim,
    this.reasonTrim,
    this.recvIron,
    this.reasonIron,
    this.ts = const {},
    this.photos = const {},
    this.pendingQty,
    this.pendingReason,
    this.pendingPhoto,
    this.pendingAt,
  });

  // quantity carried forward through the stages
  int get q2 => recvStitch ?? qty;
  int get q3 => recvTrim ?? q2;
  int get q4 => recvIron ?? q3;
  int get currentQty => stage >= 5 ? q4 : (stage == 4 ? q3 : q2);
  int get effectiveQty => stage >= 2 ? currentQty : qty;
  int get shortStitch => (recvStitch != null && recvStitch! < qty) ? qty - recvStitch! : 0;
  bool get isPending => pendingQty != null;

  factory LotLine.fromMap(Map<String, dynamic> m) => LotLine(
        id: m['id'] as String,
        lotId: m['lot_id'] as String,
        groupId: m['group_id'] as String,
        idx: asInt(m['idx']),
        size: (m['size'] as String?) ?? '',
        qty: asInt(m['qty']),
        stage: asInt(m['stage']),
        jobberId: m['jobber_id'] as String?,
        qcBy: m['qc_by'] as String?,
        trimmerId: m['trimmer_id'] as String?,
        packerId: m['packer_id'] as String?,
        recvStitch: m['recv_stitch'] == null ? null : asInt(m['recv_stitch']),
        reasonStitch: m['reason_stitch'] as String?,
        recvTrim: m['recv_trim'] == null ? null : asInt(m['recv_trim']),
        reasonTrim: m['reason_trim'] as String?,
        recvIron: m['recv_iron'] == null ? null : asInt(m['recv_iron']),
        reasonIron: m['reason_iron'] as String?,
        ts: (m['ts'] as Map?)?.cast<String, dynamic>() ?? const {},
        photos: (m['photos'] as Map?)?.cast<String, dynamic>() ?? const {},
        pendingQty: m['pending_qty'] == null ? null : asInt(m['pending_qty']),
        pendingReason: m['pending_reason'] as String?,
        pendingPhoto: m['pending_photo'] as String?,
        pendingAt: asDate(m['pending_at']),
      );
}

/// Draft used when creating a lot. One entry per size with a positive qty.
class LotDraft {
  final String challanNo;
  final String designNo;
  final String masterId;
  final List<String> colours; // 1 or 2
  final String? patternTop;
  final String? patternPant;
  final String photoUrl;
  // groups: each {colour, type, sizes: {S: n, ...}}
  final List<LotDraftGroup> groups;

  const LotDraft({
    required this.challanNo,
    required this.designNo,
    required this.masterId,
    required this.colours,
    required this.photoUrl,
    this.patternTop,
    this.patternPant,
    this.groups = const [],
  });
}

class LotDraftGroup {
  final String colour;
  final GarmentType type;
  final Map<String, int> sizes;
  const LotDraftGroup({required this.colour, required this.type, required this.sizes});
  int get total => sizes.values.fold(0, (a, b) => a + b);
}
