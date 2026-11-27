import 'enums.dart';

/// A saved set of per-piece rates. Keys: `<dept>_<garment>`,
/// dept in {cut,stitch,trim,iron}, garment in {top,pant}. e.g. `stitch_top`.
class RatePattern {
  final String id;
  final String workshopId;
  final String name;
  final Map<String, num> rates;

  const RatePattern({
    required this.id,
    required this.workshopId,
    required this.name,
    this.rates = const {},
  });

  num rate(String dept, String garment) => rates['${dept}_$garment'] ?? 0;

  factory RatePattern.fromMap(Map<String, dynamic> m) => RatePattern(
        id: m['id'] as String,
        workshopId: m['workshop_id'] as String,
        name: (m['name'] as String?) ?? '',
        rates: asRates(m['rates']),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'workshop_id': workshopId,
        'name': name,
        'rates': rates,
      };

  RatePattern copyWith({String? name, Map<String, num>? rates}) => RatePattern(
        id: id,
        workshopId: workshopId,
        name: name ?? this.name,
        rates: rates ?? this.rates,
      );
}
