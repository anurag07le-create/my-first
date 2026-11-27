import '../core/supabase.dart';
import '../models/worker.dart';

class WorkersRepo {
  Stream<List<Worker>> watch() => sb
      .from('workers')
      .stream(primaryKey: ['id'])
      .order('full_name')
      .map((rows) => rows.map(Worker.fromMap).toList());

  Future<List<Worker>> all() async {
    final rows = await sb.from('workers').select().order('full_name');
    return (rows as List).map((e) => Worker.fromMap(e)).toList();
  }

  Future<void> upsert(Worker w, {WorkerPrivate? priv}) async {
    await sb.from('workers').upsert(w.toMap());
    if (priv != null) {
      // Only write fields that are provided, so a blank form field never
      // wipes a previously stored value.
      final map = <String, dynamic>{'worker_id': w.id};
      if (priv.altMobile != null && priv.altMobile!.isNotEmpty) map['alt_mobile'] = priv.altMobile;
      if (priv.aadhaar != null && priv.aadhaar!.isNotEmpty) map['aadhaar'] = priv.aadhaar;
      if (priv.rates.isNotEmpty) map['rates'] = priv.rates;
      if (map.length > 1) await sb.from('worker_private').upsert(map);
    }
  }

  Future<WorkerPrivate?> private(String workerId) async {
    final row = await sb
        .from('worker_private')
        .select()
        .eq('worker_id', workerId)
        .maybeSingle();
    return row == null ? null : WorkerPrivate.fromMap(row);
  }

  Future<void> remove(String id) async {
    await sb.from('workers').delete().eq('id', id);
  }
}
