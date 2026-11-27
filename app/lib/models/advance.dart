import 'enums.dart';

/// A worker advance (loan) ledger entry. kind: 'given' or 'repaid'.
class Advance {
  final String id;
  final String workerId;
  final num amount;
  final String kind;
  final String? note;
  final DateTime? createdAt;

  const Advance({
    required this.id,
    required this.workerId,
    required this.amount,
    required this.kind,
    this.note,
    this.createdAt,
  });

  bool get isGiven => kind == 'given';
  num get signed => isGiven ? amount : -amount;

  factory Advance.fromMap(Map<String, dynamic> m) => Advance(
        id: m['id'] as String,
        workerId: m['worker_id'] as String,
        amount: asNum(m['amount']),
        kind: (m['kind'] as String?) ?? 'given',
        note: m['note'] as String?,
        createdAt: asDate(m['created_at']),
      );
}
