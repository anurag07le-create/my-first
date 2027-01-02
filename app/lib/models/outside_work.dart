import 'enums.dart';

String _dateStr(DateTime? d) => d == null ? '' : d.toIso8601String().split('T').first;

/// One jobber leg of a handwork challan (e.g. embroidery, then handwork).
/// A challan is a sequence of these — send → receive → forward to the next.
class HandworkLeg {
  final String jobber;
  final String workType;
  final Map<String, int> given; // colour -> pieces sent to this jobber
  final Map<String, int> received; // colour -> pieces returned by this jobber
  final num? rate;
  final DateTime? dateOut;
  final DateTime? receivedAt;

  const HandworkLeg({
    this.jobber = '',
    this.workType = '',
    this.given = const {},
    this.received = const {},
    this.rate,
    this.dateOut,
    this.receivedAt,
  });

  bool get isReceived => receivedAt != null;
  int get givenTotal => given.values.fold(0, (a, b) => a + b);
  int get receivedTotal => received.values.fold(0, (a, b) => a + b);

  static Map<String, int> _ints(dynamic v) =>
      v is Map ? v.map((k, val) => MapEntry('$k', asInt(val))) : <String, int>{};

  factory HandworkLeg.fromMap(Map<String, dynamic> m) => HandworkLeg(
        jobber: (m['jobber'] as String?) ?? '',
        workType: (m['work_type'] as String?) ?? '',
        given: _ints(m['given']),
        received: _ints(m['received']),
        rate: m['rate'] == null ? null : asNum(m['rate']),
        dateOut: asDate(m['date_out']),
        receivedAt: asDate(m['received_at']),
      );

  Map<String, dynamic> toMap() => {
        'jobber': jobber,
        'work_type': workType,
        'given': given,
        'received': received,
        'rate': rate,
        'date_out': dateOut == null ? null : _dateStr(dateOut),
        'received_at': receivedAt == null ? null : _dateStr(receivedAt),
      };

  HandworkLeg copyWith({Map<String, int>? received, DateTime? receivedAt}) => HandworkLeg(
        jobber: jobber,
        workType: workType,
        given: given,
        received: received ?? this.received,
        rate: rate,
        dateOut: dateOut,
        receivedAt: receivedAt ?? this.receivedAt,
      );
}

/// A standalone handwork / outside-job challan. Design-based: it carries a
/// design number and a chain of jobber legs. It is created, sent, received and
/// forwarded to the next jobber until marked complete, and links automatically
/// to a shop challan that shares the same design number. Reference-only — never
/// in pay. Legacy rows (no `legs`) carry a single jobber in the top-level fields.
class OutsideWork {
  final String id;
  final String? lotId; // optional legacy link to a factory lot
  final String? challanId; // the shop challan this add-on belongs to
  final String designNo;
  final String party; // legacy single-jobber name
  final String workType; // legacy
  final Map<String, int> given; // legacy
  final Map<String, int> received; // legacy
  final num? rate; // legacy
  final String? note;
  final DateTime? dateOut; // legacy
  final DateTime? receivedAt; // legacy
  final DateTime? createdAt;
  final List<HandworkLeg> legs; // the jobber chain
  final bool closed; // whole challan complete

  const OutsideWork({
    required this.id,
    this.lotId,
    this.challanId,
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
    this.legs = const [],
    this.closed = false,
  });

  /// Legs to display: the chain, or a single legacy leg for old rows.
  List<HandworkLeg> get effectiveLegs => legs.isNotEmpty
      ? legs
      : [
          HandworkLeg(
            jobber: party,
            workType: workType,
            given: given,
            received: received,
            rate: rate,
            dateOut: dateOut,
            receivedAt: receivedAt,
          )
        ];

  HandworkLeg? get currentLeg => effectiveLegs.isEmpty ? null : effectiveLegs.last;

  /// Done when explicitly closed, or (legacy) when the single leg was received.
  bool get isClosed => closed || (legs.isEmpty && receivedAt != null);

  /// Out at the current jobber, waiting to be received.
  bool get isOut => !isClosed && (currentLeg?.isReceived == false);

  /// Received from the current jobber, awaiting "forward" or "complete".
  bool get awaitingNext => !isClosed && (currentLeg?.isReceived == true);

  int get givenTotal => effectiveLegs.isEmpty ? 0 : effectiveLegs.first.givenTotal;
  int get receivedTotal => currentLeg?.receivedTotal ?? 0;
  // Back-compat alias used in a few places.
  bool get isReceived => isClosed;

  static Map<String, int> _ints(dynamic v) =>
      v is Map ? v.map((k, val) => MapEntry('$k', asInt(val))) : <String, int>{};

  factory OutsideWork.fromMap(Map<String, dynamic> m) => OutsideWork(
        id: m['id'] as String,
        lotId: m['lot_id'] as String?,
        challanId: m['challan_id'] as String?,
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
        legs: (m['legs'] is List)
            ? (m['legs'] as List)
                .map((e) => HandworkLeg.fromMap(Map<String, dynamic>.from(e as Map)))
                .toList()
            : const [],
        closed: (m['closed'] as bool?) ?? false,
      );
}
