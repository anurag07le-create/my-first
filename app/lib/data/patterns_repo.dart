import '../core/supabase.dart';
import '../models/pattern.dart';

class PatternsRepo {
  Stream<List<RatePattern>> watch() => sb
      .from('patterns')
      .stream(primaryKey: ['id'])
      .order('name')
      .map((rows) => rows.map(RatePattern.fromMap).toList());

  Future<void> upsert(RatePattern p) async {
    await sb.from('patterns').upsert(p.toMap());
  }

  Future<void> remove(String id) async {
    await sb.from('patterns').delete().eq('id', id);
  }
}
