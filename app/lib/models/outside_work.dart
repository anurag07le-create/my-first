import 'enums.dart';

/// A standalone handwork / outside-job challan (embroidery, handwork, computer
/// work, accessories, outside work). Design-based: it carries its own design
/// number and jobber, is sent, received and closed in the Handwork section, and
/// may be linked to a shop challan. Reference-only — never in pay.
/// `given` / `received` hold pieces per colour.
class OutsideWork {
  final String id;
  final String? lotId; // optional legacy link to a factory lot
  final String designNo; // design number for this handwork challan
  final String party; // jobber / outside party name
  final String workType; // optional label
  final Map<String, int> given; // colour -> pieces issued
  final Map<String, int> received; // colour -> pieces returned
  final num? rate; // agreed rate, reference only
  final String? note;
  final DateTime? dateOut;
  final DateTime? receivedAt;
  final DateTime? createdAt;

  const OutsideWork({
    required this.id,
    this.lotId,
    this.designNo = '',
    this.party = '',
    this.workType = '',
    this.given = const {},
    this.received = const {},
    this.rate,
    this.note,
    this.dateOut,
    this.receivedAt,
    this.createdAt,
  });

  int get givenTotal => given.values.fold(0, (a, b) => a + b);
  int get receivedTotal => received.values.fold(0, (a, b) => a + b);
  /// Received back = the challan is closed.
  bool get isReceived => receivedAt != null;
  bool get isClosed => receivedAt != null;

  static Map<String, int> _ints(dynamic v) =>
      v is Map ? v.map((k, val) => MapEntry('$k', asInt(val))) : <String, int>{};

  factory OutsideWork.fromMap(Map<String, dynamic> m) => OutsideWork(
        id: m['id'] as String,
        lotId: m['lot_id'] as String?,
        designNo: (m['design_no'] as String?) ?? '',
        party: (m['party'] as String?) ?? '',
        workType: (m['work_type'] as String?) ?? '',
        given: _ints(m['given']),
        received: _ints(m['received']),
        rate: m['rate'] == null ? null : asNum(m['rate']),
        note: m['note'] as String?,
        dateOut: asDate(m['date_out']),
        receivedAt: asDate(m['received_at']),
        createdAt: asDate(m['created_at']),
      );
}
