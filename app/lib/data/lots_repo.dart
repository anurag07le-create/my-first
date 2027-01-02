import 'dart:typed_data';
import '../core/supabase.dart';
import '../models/activity.dart';
import '../models/enums.dart';
import '../models/lot.dart';
import 'storage_repo.dart';

String _now() => DateTime.now().toUtc().toIso8601String();

class LotsRepo {
  static String? _ws;

  Future<String> workshopId() async {
    if (_ws != null) return _ws!;
    final row = await sb.from('workshops').select('id').limit(1).maybeSingle();
    final id = (row?['id'] as String?) ?? '';
    if (id.isNotEmpty) _ws = id; // never cache an empty id
    return id;
  }

  Stream<List<Lot>> watch() => sb
      .from('lots')
      .stream(primaryKey: ['id'])
      .order('lot_no', ascending: false)
      .map((rows) => rows.map(Lot.fromMap).toList());

  Future<Lot> byId(String id) async =>
      Lot.fromMap(await sb.from('lots').select().eq('id', id).single());

  Stream<List<LotLine>> lines(String lotId) => sb
      .from('lot_lines')
      .stream(primaryKey: ['id'])
      .eq('lot_id', lotId)
      .order('idx')
      .map((rows) => rows.map(LotLine.fromMap).toList());

  /// All lines across lots with a submission awaiting admin approval.
  Stream<List<LotLine>> pendingLines() => sb
      .from('lot_lines')
      .stream(primaryKey: ['id'])
      .map((rows) => rows.map(LotLine.fromMap).where((x) => x.isPending).toList());

  /// Every line a worker is assigned to (stitching / trimming / packing).
  /// Live; filtered client-side because realtime streams can't take an OR filter.
  Stream<List<LotLine>> linesForWorker(String workerId) => sb
      .from('lot_lines')
      .stream(primaryKey: ['id'])
      .map((rows) => rows
          .where((r) =>
              r['jobber_id'] == workerId || r['trimmer_id'] == workerId || r['packer_id'] == workerId)
          .map(LotLine.fromMap)
          .toList());

  Future<List<LotGroup>> groups(String lotId) async {
    final rows = await sb.from('lot_groups').select().eq('lot_id', lotId).order('idx');
    return (rows as List).map((e) => LotGroup.fromMap(e)).toList();
  }

  Stream<List<ActivityEvent>> activity(String lotId) => sb
      .from('activity_log')
      .stream(primaryKey: ['id'])
      .eq('lot_id', lotId)
      .order('created_at', ascending: false)
      .map((rows) => rows.map(ActivityEvent.fromMap).toList());

  Future<void> logEvent(String? lotId, String event, {bool fin = false}) async {
    await sb.from('activity_log').insert({
      'workshop_id': await workshopId(),
      'lot_id': lotId,
      'actor_id': uid,
      'event': event,
      'is_fin': fin,
    });
  }

  /// Create a lot with its groups and lines. Throws on duplicate
  /// challan/design (PostgrestException code 23505).
  Future<Lot> create(LotDraft d) async {
    final ws = await workshopId();
    final lotRow = await sb.from('lots').insert({
      'workshop_id': ws,
      'challan_no': d.challanNo,
      'design_no': d.designNo,
      'master_id': d.masterId,
      'colours': d.colours,
      'photo_url': d.photoUrl,
      'pattern_top': d.patternTop,
      'pattern_pant': d.patternPant,
    }).select().single();
    final lot = Lot.fromMap(lotRow);

    var lineIdx = 0;
    for (var gi = 0; gi < d.groups.length; gi++) {
      final g = d.groups[gi];
      final gRow = await sb.from('lot_groups').insert({
        'lot_id': lot.id,
        'idx': gi,
        'colour': g.colour,
        'type': g.type.db,
      }).select('id').single();
      final groupId = gRow['id'] as String;
      final lines = <Map<String, dynamic>>[];
      g.sizes.forEach((size, qty) {
        if (qty > 0) {
          lines.add({
            'lot_id': lot.id,
            'group_id': groupId,
            'idx': lineIdx++,
            'size': size,
            'qty': qty,
            'stage': 0,
          });
        }
      });
      if (lines.isNotEmpty) await sb.from('lot_lines').insert(lines);
    }
    await _applyPatternRates(lot);
    await logEvent(lot.id, 'Lot ${lot.lotNo} created');
    return lot;
  }

  Future<void> _applyPatternRates(Lot lot) async {
    final rates = <String, num>{};
    Future<void> add(String? pid, String garment) async {
      if (pid == null) return;
      final row = await sb.from('patterns').select('rates').eq('id', pid).maybeSingle();
      final r = asRates(row?['rates']);
      for (final dept in ['cut', 'stitch', 'trim', 'iron']) {
        final v = r['${dept}_$garment'];
        if (v != null && v > 0) rates['${dept}_$garment'] = v;
      }
    }

    await add(lot.patternTop, 'top');
    await add(lot.patternPant, 'pant');
    if (rates.isNotEmpty) {
      await sb.from('lots').update({'rates': rates}).eq('id', lot.id);
    }
  }

  Future<void> setRates(String lotId, Map<String, num> rates) async {
    await sb.from('lots').update({'rates': rates}).eq('id', lotId);
    await logEvent(lotId, 'Rates updated', fin: true);
  }

  /// Distinct lots a worker is currently active on (assigned + still at their
  /// work stage: stitching=1, trimming=3, packing=4). Used to cap active lots.
  Future<Set<String>> workerActiveLots(String workerId) async {
    final rows = await sb
        .from('lot_lines')
        .select('lot_id, stage, jobber_id, trimmer_id, packer_id')
        .or('jobber_id.eq.$workerId,trimmer_id.eq.$workerId,packer_id.eq.$workerId');
    final lots = <String>{};
    for (final r in rows as List) {
      final stage = (r['stage'] as num).toInt();
      final active = (r['jobber_id'] == workerId && stage == 1) ||
          (r['trimmer_id'] == workerId && stage == 3) ||
          (r['packer_id'] == workerId && stage == 4);
      if (active) lots.add(r['lot_id'] as String);
    }
    return lots;
  }

  /// Admin-set limit (workshops.max_active_lots); 2 when unset.
  Future<int> _maxActiveLots() async {
    final ws = await workshopId();
    if (ws.isEmpty) return 2;
    // select() rather than naming the column, so assigning still works before patch-036.
    final row = await sb.from('workshops').select().eq('id', ws).maybeSingle();
    return (row?['max_active_lots'] as num?)?.toInt() ?? 2;
  }

  /// A worker may hold at most [_maxActiveLots] active lots at a time.
  Future<void> _capActiveLots(String workerId, String lotId) async {
    final max = await _maxActiveLots();
    final active = await workerActiveLots(workerId);
    if (active.length >= max && !active.contains(lotId)) {
      throw Exception('This worker already has $max active lots. Finish one before assigning another.');
    }
  }

  // ---- stage transitions (pass the current line so ts merges correctly) ----
  Future<void> assignStitch(LotLine x, String workerId, String label) async {
    await _capActiveLots(workerId, x.lotId);
    final ts = {...x.ts, 'j': _now()};
    final res = await sb.from('lot_lines').update({'jobber_id': workerId, 'stage': 1, 'ts': ts}).eq('id', x.id).eq('stage', x.stage).select('id');
    if ((res as List).isEmpty) throw Exception('This job already changed — pull down to refresh.');
    await logEvent(x.lotId, 'Stitching assigned: $label');
  }

  /// Split a pending size across several jobbers (patch-037). The server swaps
  /// the line for one stitching line per jobber; shares must add up to x.qty.
  Future<void> splitLine(LotLine x, List<({String jobberId, int pieces})> shares) async {
    for (final s in shares) {
      await _capActiveLots(s.jobberId, x.lotId);
    }
    await sb.rpc('split_lot_line', params: {
      'p_line_id': x.id,
      'p_shares': shares.map((s) => {'jobber_id': s.jobberId, 'pieces': s.pieces}).toList(),
    });
    await logEvent(x.lotId, 'Split ${x.size} across ${shares.length} jobbers');
  }

  Future<void> changeJobber(LotLine x, String label) async {
    final ts = {...x.ts}..remove('j');
    await sb.from('lot_lines').update({
      'jobber_id': null, 'stage': 0, 'recv_stitch': null, 'reason_stitch': null, 'ts': ts,
    }).eq('id', x.id);
    await logEvent(x.lotId, 'Jobber removed: $label');
  }

  /// Worker/admin SUBMITS received pieces for admin approval (no stage change).
  /// The caller's own payable worker id (find-or-create, linked by login), so
  /// work a worker submits is attributed to them and shows up in Pay.
  Future<String?> ensureMyWorker() async {
    final res = await sb.rpc('ensure_my_worker');
    final s = '${res ?? ''}';
    return s.isEmpty ? null : s;
  }

  /// The caller's own per-worker rate overrides (lot rates are the fallback).
  Future<Map<String, num>> myWorkerRates() async {
    final res = await sb.rpc('my_worker_rates');
    return asRates(res);
  }

  /// Amount the caller has already been paid, summed per lot id.
  Future<Map<String, num>> myPaidByLot() async {
    final rows = await sb.rpc('my_payments');
    final m = <String, num>{};
    for (final r in (rows as List? ?? const [])) {
      final lid = r['lot_id'] as String?;
      if (lid != null) m[lid] = (m[lid] ?? 0) + asNum(r['amount']);
    }
    return m;
  }

  /// Worker/admin SUBMITS received pieces for admin approval (no stage change).
  /// When [workerId] is given (a worker submitting via the worker app), that
  /// person is stamped as the worker for this stage so Pay credits them.
  Future<void> recordReceived(LotLine x, int qty, String? reason, String label,
      {String photoPath = '', String? workerId}) async {
    final upd = <String, dynamic>{
      'pending_qty': qty,
      'pending_reason': reason,
      'pending_photo': photoPath.isEmpty ? null : photoPath,
      'pending_by': uid,
      'pending_at': _now(),
    };
    if (workerId != null) {
      final field = const {1: 'jobber_id', 2: 'qc_by', 3: 'trimmer_id', 4: 'packer_id'}[x.stage];
      if (field != null) upd[field] = workerId;
    }
    final res = await sb.from('lot_lines').update(upd).eq('id', x.id).eq('stage', x.stage).select('id');
    if ((res as List).isEmpty) throw Exception('This job already moved on — pull down to refresh.');
    await logEvent(x.lotId, 'Submitted for approval: $label, $qty');
  }

  /// Admin approves a pending submission: applies the pieces and advances.
  Future<void> approvePending(LotLine x, String label) async {
    if (x.pendingQty == null) return;
    final qty = x.pendingQty!;
    final reason = x.pendingReason;
    final ts = {...x.ts};
    final upd = <String, dynamic>{};
    String ev;
    if (x.stage == 1) {
      upd.addAll({'recv_stitch': qty, 'reason_stitch': reason, 'stage': 2});
      ts['2'] = _now();
      ev = 'Stitching approved';
    } else if (x.stage == 2) {
      upd.addAll({'stage': 3});
      ts['3'] = _now();
      ev = 'QC approved';
    } else if (x.stage == 3) {
      upd.addAll({'recv_trim': qty, 'reason_trim': reason, 'stage': 4});
      ts['4'] = _now();
      ev = 'Trimming approved';
    } else {
      upd.addAll({'recv_iron': qty, 'reason_iron': reason, 'stage': 5});
      ts['5'] = _now();
      ev = 'Packing approved';
    }
    upd['ts'] = ts;
    if (x.pendingPhoto != null) upd['photos'] = {...x.photos, '${x.stage}': x.pendingPhoto};
    upd.addAll({'pending_qty': null, 'pending_reason': null, 'pending_photo': null, 'pending_by': null, 'pending_at': null});
    await sb.from('lot_lines').update(upd).eq('id', x.id);
    final short = reason != null && reason.isNotEmpty ? ' ($reason)' : '';
    await logEvent(x.lotId, '$ev: $label, $qty$short');
  }

  /// Admin rejects a pending submission: clears it, line stays for resubmit.
  Future<void> rejectPending(LotLine x, String label) async {
    await sb.from('lot_lines').update({
      'pending_qty': null, 'pending_reason': null, 'pending_photo': null, 'pending_by': null, 'pending_at': null,
    }).eq('id', x.id);
    await logEvent(x.lotId, 'Submission rejected: $label');
  }

  /// A manager records the assigned worker's completed pieces and advances the
  /// stage directly (workers only view; the manager receives on their behalf).
  /// The already-assigned worker keeps the credit, so Pay stays correct.
  Future<void> managerReceive(LotLine x, int qty, String? reason, String label) async {
    final ts = {...x.ts};
    final upd = <String, dynamic>{};
    String ev;
    if (x.stage == 1) {
      upd.addAll({'recv_stitch': qty, 'reason_stitch': reason, 'stage': 2});
      ts['2'] = _now();
      ev = 'Stitching received';
    } else if (x.stage == 3) {
      upd.addAll({'recv_trim': qty, 'reason_trim': reason, 'stage': 4});
      ts['4'] = _now();
      ev = 'Trimming received';
    } else {
      upd.addAll({'recv_iron': qty, 'reason_iron': reason, 'stage': 5});
      ts['5'] = _now();
      ev = 'Packing received';
    }
    upd['ts'] = ts;
    final res = await sb.from('lot_lines').update(upd).eq('id', x.id).eq('stage', x.stage).select('id');
    if ((res as List).isEmpty) throw Exception('This job already moved on — pull down to refresh.');
    final short = reason != null && reason.isNotEmpty ? ' ($reason)' : '';
    await logEvent(x.lotId, '$ev: $label, $qty$short');
  }

  /// Admin only: undo the last receipt — send the line back one stage, clearing
  /// the pieces/reason recorded on the way in and any pending submission. Used
  /// when a stage was received/completed by mistake. Applies to every stage.
  Future<void> undoStage(LotLine x, String label) async {
    final cur = x.stage;
    if (cur <= 1) {
      throw Exception('Nothing to undo — this job is still at the first stage.');
    }
    final ts = {...x.ts};
    final upd = <String, dynamic>{'stage': cur - 1};
    String ev;
    if (cur == 2) {
      upd.addAll({'recv_stitch': null, 'reason_stitch': null});
      ev = 'Stitching undone';
    } else if (cur == 3) {
      ev = 'QC undone';
    } else if (cur == 4) {
      upd.addAll({'recv_trim': null, 'reason_trim': null});
      ev = 'Trimming undone';
    } else {
      upd.addAll({'recv_iron': null, 'reason_iron': null});
      ev = 'Packing undone';
    }
    ts.remove('$cur');
    upd['ts'] = ts;
    // Clear any pending submission sitting on the line too.
    upd.addAll({
      'pending_qty': null,
      'pending_reason': null,
      'pending_photo': null,
      'pending_by': null,
      'pending_at': null,
    });
    final res =
        await sb.from('lot_lines').update(upd).eq('id', x.id).eq('stage', cur).select('id');
    if ((res as List).isEmpty) {
      throw Exception('This job already moved on — pull down to refresh.');
    }
    await logEvent(x.lotId, '$ev: $label');
  }

  Future<void> qcApprove(LotLine x, String label, {String? workerId}) async {
    final ts = {...x.ts, '3': _now()};
    final upd = <String, dynamic>{'stage': 3, 'ts': ts};
    if (workerId != null) upd['qc_by'] = workerId;
    final res = await sb.from('lot_lines').update(upd).eq('id', x.id).eq('stage', 2).select('id');
    if ((res as List).isEmpty) throw Exception('This job already moved on — pull down to refresh.');
    await logEvent(x.lotId, 'QC approved: $label');
  }

  /// field: 'trimmer_id' or 'packer_id'
  Future<void> assignWorker(LotLine x, String field, String workerId, String label) async {
    await _capActiveLots(workerId, x.lotId);
    final key = field == 'trimmer_id' ? 'tj' : 'ij';
    final ts = {...x.ts, key: _now()};
    await sb.from('lot_lines').update({field: workerId, 'ts': ts}).eq('id', x.id);
    final noun = field == 'trimmer_id' ? 'Trimmer' : 'Packer';
    await logEvent(x.lotId, '$noun assigned: $label');
  }

  Future<void> changeWorker(LotLine x, String field, String label) async {
    final key = field == 'trimmer_id' ? 'tj' : 'ij';
    final ts = {...x.ts}..remove(key);
    await sb.from('lot_lines').update({field: null, 'ts': ts}).eq('id', x.id);
    final noun = field == 'trimmer_id' ? 'Trimmer' : 'Packer';
    await logEvent(x.lotId, '$noun removed: $label');
  }

  // ------------------------------ sample approval -------------------------
  /// Upload the cutting sample photo (cutting/admin). Sets status -> pending.
  Future<void> setSamplePhoto(String lotId, Uint8List bytes) async {
    final path = await StorageRepo()
        .upload('lot-photos', bytes, 'sample/$lotId-${DateTime.now().millisecondsSinceEpoch}.jpg');
    await sb.rpc('set_sample_photo', params: {'p_lot_id': lotId, 'p_url': path});
    await logEvent(lotId, 'Sample photo uploaded');
  }

  /// Sample approver (or admin) approves the sample — the lot can now be stitched.
  Future<void> approveSample(String lotId) async {
    await sb.rpc('approve_sample', params: {'p_lot_id': lotId});
    await logEvent(lotId, 'Sample approved');
  }

  /// Send the sample back with a remark (status -> pending; photo cleared) so the
  /// factory can upload a fresh sample for re-approval.
  Future<void> rejectSample(String lotId, {String? note}) async {
    await sb.rpc('reject_sample', params: {'p_lot_id': lotId, 'p_note': note});
    await logEvent(lotId, note == null || note.isEmpty ? 'Sample sent back' : 'Sample sent back: $note');
  }

  Future<void> saveInvoice(String lotId, String inv) async {
    await sb.from('lots').update({'invoice_no': inv, 'invoiced_at': _now()}).eq('id', lotId);
    await logEvent(lotId, 'Invoice saved: $inv');
  }

  Future<void> close(String lotId) async {
    await sb.from('lots').update({'closed_at': _now()}).eq('id', lotId);
    await logEvent(lotId, 'Lot closed');
  }

  Future<void> deleteLot(String lotId) async {
    await logEvent(lotId, 'Lot deleted');
    await sb.from('lots').delete().eq('id', lotId);
  }
}
