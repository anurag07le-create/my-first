import 'enums.dart';

class Profile {
  final String id;
  final String? workshopId;
  final String fullName;
  final AppRole? role;
  final String language; // en | hi | gu
  final String status; // pending | active | removed

  const Profile({
    required this.id,
    this.workshopId,
    this.fullName = '',
    this.role,
    this.language = 'en',
    this.status = 'pending',
  });

  bool get isAdmin => role == AppRole.admin;
  bool get approved => role != null && status != 'removed';

  factory Profile.fromMap(Map<String, dynamic> m) => Profile(
        id: m['id'] as String,
        workshopId: m['workshop_id'] as String?,
        fullName: (m['full_name'] as String?) ?? '',
        role: AppRole.fromDb(m['role'] as String?),
        language: (m['language'] as String?) ?? 'en',
        status: (m['status'] as String?) ?? 'pending',
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'workshop_id': workshopId,
        'full_name': fullName,
        'role': role?.db,
        'language': language,
        'status': status,
      };

  Profile copyWith({
    String? workshopId,
    String? fullName,
    AppRole? role,
    String? language,
    String? status,
  }) =>
      Profile(
        id: id,
        workshopId: workshopId ?? this.workshopId,
        fullName: fullName ?? this.fullName,
        role: role ?? this.role,
        language: language ?? this.language,
        status: status ?? this.status,
      );
}
