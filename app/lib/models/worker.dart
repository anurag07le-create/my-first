import 'enums.dart';

class Worker {
  final String id;
  final String workshopId;
  final String? userId;
  final String fullName;
  final String mobile;
  final String photoUrl; // required
  final List<WorkType> types;
  final String? email;
  final String? alterNo; // unique employee ID to identify the worker
  final bool isActive;

  const Worker({
    required this.id,
    required this.workshopId,
    this.userId,
    required this.fullName,
    required this.mobile,
    required this.photoUrl,
    this.types = const [],
    this.email,
    this.alterNo,
    this.isActive = true,
  });

  bool hasType(WorkType t) => types.contains(t);

  factory Worker.fromMap(Map<String, dynamic> m) => Worker(
        id: m['id'] as String,
        workshopId: m['workshop_id'] as String,
        userId: m['user_id'] as String?,
        fullName: (m['full_name'] as String?) ?? '',
        mobile: (m['mobile'] as String?) ?? '',
        photoUrl: (m['photo_url'] as String?) ?? '',
        types: ((m['types'] as List?) ?? const [])
            .map((e) => WorkType.fromDb('$e'))
            .whereType<WorkType>()
            .toList(),
        email: m['email'] as String?,
        alterNo: m['alter_no'] as String?,
        isActive: (m['is_active'] as bool?) ?? true,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'workshop_id': workshopId,
        'user_id': userId,
        'full_name': fullName,
        'mobile': mobile,
        'photo_url': photoUrl,
        'types': types.map((t) => t.db).toList(),
        'email': email,
        'alter_no': alterNo,
        'is_active': isActive,
      };

  Worker copyWith({
    String? fullName,
    String? mobile,
    String? photoUrl,
    List<WorkType>? types,
    String? email,
    String? alterNo,
    bool? isActive,
  }) =>
      Worker(
        id: id,
        workshopId: workshopId,
        userId: userId,
        fullName: fullName ?? this.fullName,
        mobile: mobile ?? this.mobile,
        photoUrl: photoUrl ?? this.photoUrl,
        types: types ?? this.types,
        email: email ?? this.email,
        alterNo: alterNo ?? this.alterNo,
        isActive: isActive ?? this.isActive,
      );
}

class WorkerPrivate {
  final String workerId;
  final String? altMobile;
  final String? aadhaar;
  final Map<String, num> rates; // optional per-worker rate overrides, keys like 'stitch_top'
  const WorkerPrivate({required this.workerId, this.altMobile, this.aadhaar, this.rates = const {}});

  factory WorkerPrivate.fromMap(Map<String, dynamic> m) => WorkerPrivate(
        workerId: m['worker_id'] as String,
        altMobile: m['alt_mobile'] as String?,
        aadhaar: m['aadhaar'] as String?,
        rates: asRates(m['rates']),
      );
}
