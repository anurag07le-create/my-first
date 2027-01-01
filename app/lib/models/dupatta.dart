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
