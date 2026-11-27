enum AppRole {
  admin,
  cutting,
  stitching,
  qc,
  trimming,
  packing;

  String get db => name;

  /// Human label (English; localise at the UI layer where needed).
  String get label => switch (this) {
        AppRole.admin => 'Admin',
        AppRole.cutting => 'Cutting',
        AppRole.stitching => 'Stitching',
        AppRole.qc => 'Quality check',
        AppRole.trimming => 'Thread trimming',
        AppRole.packing => 'Ironing & packing',
      };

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
