import 'enums.dart';

/// One dupatta-stock entry (pieces of a design/colour inwarded). Dupattas are
/// counted in pieces. Dying challans and lot attachment draw down from this.
class DupattaStock {
  final String id;
  final String designNo;
  final String colour;
  final int pieces;
  final String? note;
  final DateTime? createdAt;

  const DupattaStock({
    required this.id,
    this.designNo = '',
    this.colour = '',
    this.pieces = 0,
    this.note,
    this.createdAt,
  });

  factory DupattaStock.fromMap(Map<String, dynamic> m) => DupattaStock(
        id: m['id'] as String,
        designNo: (m['design_no'] as String?) ?? '',
        colour: (m['colour'] as String?) ?? '',
        pieces: asInt(m['pieces']),
        note: m['note'] as String?,
        createdAt: asDate(m['created_at']),
      );
}

/// A dupatta dying challan: pieces sent to a dyer, then received back dyed.
class DupattaDying {
  final String id;
  final String dyer;
  final String designNo;
  final String colour;
  final int piecesSent;
  final int? piecesReceived;
  final DateTime? dateOut;
  final DateTime? receivedAt;
  final String? note;
  final DateTime? createdAt;

  const DupattaDying({
    required this.id,
    this.dyer = '',
    this.designNo = '',
    this.colour = '',
    this.piecesSent = 0,
    this.piecesReceived,
    this.dateOut,
    this.receivedAt,
    this.note,
    this.createdAt,
  });

  bool get isReceived => receivedAt != null;

  factory DupattaDying.fromMap(Map<String, dynamic> m) => DupattaDying(
        id: m['id'] as String,
        dyer: (m['dyer'] as String?) ?? '',
        designNo: (m['design_no'] as String?) ?? '',
        colour: (m['colour'] as String?) ?? '',
        piecesSent: asInt(m['pieces_sent']),
        piecesReceived: m['pieces_received'] == null ? null : asInt(m['pieces_received']),
        dateOut: asDate(m['date_out']),
        receivedAt: asDate(m['received_at']),
        note: m['note'] as String?,
        createdAt: asDate(m['created_at']),
      );
}

/// Dyed dupattas attached to a shop (top/bottom) challan.
class DupattaAttach {
  final String id;
  final String? challanId;
  final String? lotId;
  final String designNo;
  final int pieces;
  final DateTime? createdAt;

  const DupattaAttach({
    required this.id,
    this.challanId,
    this.lotId,
    this.designNo = '',
    this.pieces = 0,
    this.createdAt,
  });

  factory DupattaAttach.fromMap(Map<String, dynamic> m) => DupattaAttach(
        id: m['id'] as String,
        challanId: m['challan_id'] as String?,
        lotId: m['lot_id'] as String?,
        designNo: (m['design_no'] as String?) ?? '',
        pieces: asInt(m['pieces']),
        createdAt: asDate(m['created_at']),
      );
}
