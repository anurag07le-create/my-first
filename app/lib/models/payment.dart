import 'enums.dart';

/// A computed amount owed to a worker for a piece of work on a lot.
class PayItem {
  final String lotId;
  final int lotNo;
  final String workerId;
  final String payeeName;
  final String payKey; // e.g. stitch_top:<workerId>
  final String kind; // Stitching / Cutting / ...
  final String category; // top | pant | trim | press | cut
  final int pieces;
  final num amount; // total earned
  final num paid; // already paid
  final String? calc;

  const PayItem({
    required this.lotId,
    required this.lotNo,
    required this.workerId,
    required this.payeeName,
    required this.payKey,
    required this.kind,
    required this.category,
    required this.pieces,
    required this.amount,
    this.paid = 0,
    this.calc,
  });

  num get due {
    final d = amount - paid;
    return d <= 0 ? 0 : (d * 100).round() / 100;
  }
}

/// A recorded payment (ledger row from the `payments` table).
class Payment {
  final String id;
  final String workshopId;
  final String? lotId;
  final String? workerId;
  final String payKey;
  final String kind;
  final num amount;
  final PayMode mode;
  final String? slipUrl;
  final String? note;
  final DateTime? paidAt;

  const Payment({
    required this.id,
    required this.workshopId,
    this.lotId,
    this.workerId,
    required this.payKey,
    required this.kind,
    required this.amount,
    this.mode = PayMode.cash,
    this.slipUrl,
    this.note,
    this.paidAt,
  });

  factory Payment.fromMap(Map<String, dynamic> m) => Payment(
        id: m['id'] as String,
        workshopId: m['workshop_id'] as String,
        lotId: m['lot_id'] as String?,
        workerId: m['worker_id'] as String?,
        payKey: (m['pay_key'] as String?) ?? '',
        kind: (m['kind'] as String?) ?? '',
        amount: asNum(m['amount']),
        mode: PayMode.fromDb(m['mode'] as String?),
        slipUrl: m['slip_url'] as String?,
        note: m['note'] as String?,
        paidAt: asDate(m['paid_at']),
      );
}
