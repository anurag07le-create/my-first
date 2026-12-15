enum AppRole {
  admin,
  cutting,
  stitching,
  qc,
  trimming,
  packing,
  // team-member "incharge" roles: assign jobbers to a stage + approve their work
  stitch_incharge,
  trim_incharge,
  pack_incharge,
  // shop side: raw-material / cloth tracking (stock, inward, challans)
  shop, // "Shop admin" — full shop access incl. Settings (series + letterhead)
  shop_manager, // full day-to-day shop access, but not the Settings screen
  sample_approver, // approves cutting samples before a lot can be stitched
  viewer; // read-only access to the sides they're given (no money, no changes)

  String get db => name;

  /// Human label (English; localise at the UI layer where needed).
  String get label => switch (this) {
        AppRole.admin => 'Admin',
        AppRole.cutting => 'Cutting manager (create lots)',
        AppRole.qc => 'QC manager',
        AppRole.stitch_incharge => 'Stitching manager',
        AppRole.trim_incharge => 'Trimming manager',
        AppRole.pack_incharge => 'Packing manager',
        AppRole.stitching => 'Stitching worker',
        AppRole.trimming => 'Trimming worker',
        AppRole.packing => 'Packing worker',
        AppRole.shop => 'Shop admin (full access)',
        AppRole.shop_manager => 'Shop manager',
        AppRole.sample_approver => 'Sample approver',
        AppRole.viewer => 'View only',
      };

  /// Shop-side access: the raw-material / cloth tracking side (either shop role).
  bool get isShop => this == AppRole.shop || this == AppRole.shop_manager;

  /// The full "Shop admin" role (can also open Shop Settings). The limited
  /// Shop manager does everything else but not Settings.
  bool get isShopAdmin => this == AppRole.shop;

  bool get isViewer => this == AppRole.viewer;
  bool get isSampleApprover => this == AppRole.sample_approver;

  /// Managers assign work and approve; they never see money.
  bool get isManager =>
      this == AppRole.cutting ||
      this == AppRole.qc ||
      this == AppRole.stitch_incharge ||
      this == AppRole.trim_incharge ||
      this == AppRole.pack_incharge;

  /// A jobber role does the hand-work at this stage (submits pieces).
  int? get jobberStage => switch (this) {
        AppRole.stitching => 1,
        AppRole.trimming => 3,
        AppRole.packing => 4,
        _ => null,
      };

  /// An incharge role assigns jobbers to + approves this work stage.
  int? get inchargeStage => switch (this) {
        AppRole.stitch_incharge => 1,
        AppRole.trim_incharge => 3,
        AppRole.pack_incharge => 4,
        _ => null,
      };

  bool get isJobber => jobberStage != null;
  bool get isIncharge => inchargeStage != null;

  static AppRole? fromDb(String? s) {
    for (final r in AppRole.values) {
      if (r.name == s) return r;
    }
    return null;
  }
}

enum WorkType {
  cut,
  top,
  pant,
  trim,
  qc,
  iron;

  String get db => name;

  String get label => switch (this) {
        WorkType.cut => 'Cutting',
        WorkType.top => 'Top stitching',
        WorkType.pant => 'Pant stitching',
        WorkType.trim => 'Thread trimming',
        WorkType.qc => 'QC',
        WorkType.iron => 'Ironing & packing',
      };

  static WorkType? fromDb(String? s) {
    for (final t in WorkType.values) {
      if (t.name == s) return t;
    }
    return null;
  }
}

enum GarmentType {
  top,
  pant;

  String get db => name;
  String get label => this == GarmentType.top ? 'Tops' : 'Pants';

  static GarmentType fromDb(String? s) =>
      s == 'pant' ? GarmentType.pant : GarmentType.top;
}

enum PayMode {
  cash,
  upi,
  other;

  String get db => name;
  String get label => switch (this) {
        PayMode.cash => 'Cash',
        PayMode.upi => 'UPI',
        PayMode.other => 'Other',
      };

  static PayMode fromDb(String? s) {
    for (final m in PayMode.values) {
      if (m.name == s) return m;
    }
    return PayMode.cash;
  }
}

/// Safe numeric parse for Supabase values (int | double | String | null).
num asNum(dynamic v) => v is num ? v : num.tryParse('${v ?? ''}') ?? 0;
int asInt(dynamic v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0);
DateTime? asDate(dynamic v) => v == null ? null : DateTime.tryParse('$v');
List<String> asStringList(dynamic v) =>
    v is List ? v.map((e) => '$e').toList() : const [];
Map<String, num> asRates(dynamic v) {
  if (v is Map) {
    return v.map((k, val) => MapEntry('$k', asNum(val)));
  }
  return {};
}
