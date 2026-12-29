import 'enums.dart';

class Profile {
  final String id;
  final String? workshopId;
  final String fullName;
  final AppRole? role; // primary role (used for shell routing)
  final List<AppRole> roles; // full set of accesses a person holds
  final String language; // en | hi | gu
  final String status; // pending | active | removed
  final String? photoUrl;
  final String? mobile;
  final bool mustResetPin;

  const Profile({
    required this.id,
    this.workshopId,
    this.fullName = '',
    this.role,
    this.roles = const [],
    this.language = 'en',
    this.status = 'pending',
    this.photoUrl,
    this.mobile,
    this.mustResetPin = false,
  });

  bool get isAdmin => role == AppRole.admin || roles.contains(AppRole.admin);
  bool get approved => (role != null || roles.isNotEmpty) && status != 'removed';

  /// All accesses this person holds (array + legacy primary role).
  List<AppRole> get allRoles =>
      {if (role != null) role!, ...roles}.toList();

  /// Can enter the Shop (raw-material) side (shop roles, or a viewer).
  bool get canShop => isAdmin || allRoles.any((r) => r.isShop || r.isViewer);

  /// Can enter the Factory (stitching) side: admin, or any non-shop access.
  bool get canFactory => isAdmin || allRoles.any((r) => !r.isShop);

  /// Can enter the standalone Handwork side (admin only).
  bool get canHandwork => isAdmin;

  /// Approves cutting samples (admin or the sample-approver role).
  bool get isSampleApprover => isAdmin || allRoles.any((r) => r.isSampleApprover);

  /// A pure view-only login: holds only the viewer role, so every create / edit
  /// / assign / approve / delete control is hidden. (Admins are never read-only.)
  bool get readOnly =>
      !isAdmin && allRoles.isNotEmpty && allRoles.every((r) => r.isViewer);

  /// Editing existing records (stock inward, rates, patterns, …) is admin-only.
  bool get canEditData => isAdmin;

  /// Can delete / restore shop stock-inward receipts and outside challans:
  /// admin or Shop manager only.
  bool get canDeleteShop => isAdmin || allRoles.contains(AppRole.shop_manager);

  /// True when this person has access to both sides (needs a chooser).
  bool get hasBothSides => canShop && canFactory;

  /// Can open Shop Settings (challan-number series + firm letterhead):
  /// workspace admin or the full "Shop admin" role, never a Shop manager.
  bool get canEditShopSettings =>
      isAdmin || allRoles.any((r) => r.isShopAdmin);

  factory Profile.fromMap(Map<String, dynamic> m) {
    final single = AppRole.fromDb(m['role'] as String?);
    final parsed = (m['roles'] as List?)
            ?.map((e) => AppRole.fromDb('$e'))
            .whereType<AppRole>()
            .toList() ??
        <AppRole>[];
    final roles = parsed.isNotEmpty ? parsed : (single != null ? [single] : <AppRole>[]);
    return Profile(
      id: m['id'] as String,
      workshopId: m['workshop_id'] as String?,
      fullName: (m['full_name'] as String?) ?? '',
      role: single ?? (roles.isNotEmpty ? roles.first : null),
      roles: roles,
      language: (m['language'] as String?) ?? 'en',
      status: (m['status'] as String?) ?? 'pending',
      photoUrl: m['photo_url'] as String?,
      mobile: m['mobile'] as String?,
      mustResetPin: (m['must_reset_pin'] as bool?) ?? false,
    );
  }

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
    List<AppRole>? roles,
    String? language,
    String? status,
  }) =>
      Profile(
        id: id,
        workshopId: workshopId ?? this.workshopId,
        fullName: fullName ?? this.fullName,
        role: role ?? this.role,
        roles: roles ?? this.roles,
        language: language ?? this.language,
        status: status ?? this.status,
      );
}
