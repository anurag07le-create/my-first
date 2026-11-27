import 'enums.dart';

class ActivityEvent {
  final int id;
  final String? lotId;
  final String? actorId;
  final String event;
  final bool isFin;
  final DateTime? createdAt;

  const ActivityEvent({
    required this.id,
    this.lotId,
    this.actorId,
    required this.event,
    this.isFin = false,
    this.createdAt,
  });

  factory ActivityEvent.fromMap(Map<String, dynamic> m) => ActivityEvent(
        id: asInt(m['id']),
        lotId: m['lot_id'] as String?,
        actorId: m['actor_id'] as String?,
        event: (m['event'] as String?) ?? '',
        isFin: (m['is_fin'] as bool?) ?? false,
        createdAt: asDate(m['created_at']),
      );
}
