import '../core/supabase.dart';
import '../models/enums.dart';
import '../models/lot.dart';
import '../models/payment.dart';

class PaymentsRepo {
  Future<String> _workshopId() async {
    final row = await sb.from('workshops').select('id').limit(1).maybeSingle();
    return (row?['id'] as String?) ?? '';
  }

  /// Computes every amount owed across all lots (admin-only; reads payments).
  Future<List<PayItem>> computeDues() async {
    final lots = ((await sb.from('lots').select()) as List).map((e) => Lot.fromMap(e)).toList();
    final lines = ((await sb.from('lot_lines').select()) as List).map((e) => LotLine.fromMap(e)).toList();
    final groupRows = (await sb.from('lot_groups').select()) as List;
    final workerRows = (await sb.from('workers').select('id,full_name')) as List;
    final payRows = (await sb.from('payments').select('lot_id,pay_key,amount')) as List;
    final wpRows = (await sb.from('worker_private').select('worker_id, rates')) as List;
    final workerRates = <String, Map<String, num>>{
      for (final w in wpRows) w['worker_id'] as String: asRates(w['rates']),
    };

    final groupType = <String, GarmentType>{
      for (final g in groupRows) g['id'] as String: GarmentType.fromDb(g['type'] as String?),
    };
    final wname = <String, String>{
      for (final w in workerRows) w['id'] as String: (w['full_name'] as String?) ?? '',
    };
    final paid = <String, num>{};
    for (final p in payRows) {
      final k = '${p['lot_id']}|${p['pay_key']}';
      paid[k] = (paid[k] ?? 0) + asNum(p['amount']);
    }
    final linesByLot = <String, List<LotLine>>{};
    for (final l in lines) {
      (linesByLot[l.lotId] ??= []).add(l);
    }

    final items = <PayItem>[];
    for (final lot in lots) {
      final ll = linesByLot[lot.id] ?? const [];
      GarmentType gt(LotLine x) => groupType[x.groupId] ?? GarmentType.top;
      // worker override rate falls back to the lot rate when not set
      num wrate(String? wid, String dept, GarmentType t) {
        final key = '${dept}_${t.db}';
        final wr = wid == null ? null : workerRates[wid];
        return (wr == null ? null : wr[key]) ?? lot.rates[key] ?? 0;
      }

      void add(String key, String kind, String cat, String wid, int pcs, num amt, String? calc) {
        final a = (amt * 100).round() / 100;
        if (a <= 0) return;
        items.add(PayItem(
          lotId: lot.id,
          lotNo: lot.lotNo,
          workerId: wid,
          payeeName: wname[wid] ?? '',
          payKey: key,
          kind: kind,
          category: cat,
          pieces: pcs,
          amount: a,
          paid: paid['${lot.id}|$key'] ?? 0,
          calc: calc,
        ));
      }

      // cutting
      if (lot.masterId != null && lot.masterId!.isNotEmpty) {
        var pieces = 0;
        num amt = 0;
        final parts = <String>[];
        for (final t in GarmentType.values) {
          final p = ll.where((x) => gt(x) == t).fold<int>(0, (a, x) => a + x.qty);
          final r = wrate(lot.masterId, 'cut', t);
          pieces += p;
          amt += p * r;
          if (p > 0 && r > 0) parts.add('$p ${t.label.toLowerCase()} × ₹$r');
        }
        add('cut', 'Cutting', 'cut', lot.masterId!, pieces, amt, parts.join(' + '));
      }

      // stitching by jobber & garment
      final jobbers = {for (final x in ll) if (x.jobberId != null) x.jobberId!};
      for (final t in GarmentType.values) {
        for (final jid in jobbers) {
          final rows = ll.where((x) => x.jobberId == jid && x.stage >= 2 && gt(x) == t);
          final pcs = rows.fold<int>(0, (a, x) => a + x.q2);
          final r = wrate(jid, 'stitch', t);
          add('stitch_${t.db}:$jid', 'Stitching, ${t.label.toLowerCase()}', t.db, jid,
              pcs, pcs * r, (pcs > 0 && r > 0) ? '$pcs × ₹$r' : null);
        }
      }

      // trimming by trimmer
      final trimmers = {for (final x in ll) if (x.trimmerId != null) x.trimmerId!};
      for (final tid in trimmers) {
        var pcs = 0;
        num amt = 0;
        for (final x in ll.where((x) => x.trimmerId == tid && x.stage >= 4)) {
          pcs += x.q3;
          amt += x.q3 * wrate(tid, 'trim', gt(x));
        }
        add('trim:$tid', 'Thread trimming', 'trim', tid, pcs, amt, null);
      }

      // ironing by packer
      final packers = {for (final x in ll) if (x.packerId != null) x.packerId!};
      for (final pid in packers) {
        var pcs = 0;
        num amt = 0;
        for (final x in ll.where((x) => x.packerId == pid && x.stage >= 5)) {
          pcs += x.q4;
          amt += x.q4 * wrate(pid, 'iron', gt(x));
        }
        add('iron:$pid', 'Ironing & packing', 'press', pid, pcs, amt, null);
      }
    }
    return items;
  }

  /// Records a payment for each item's outstanding due.
  Future<void> markPaid(List<PayItem> items,
      {PayMode mode = PayMode.cash, String? slipUrl, String? note}) async {
    final ws = await _workshopId();
    final rows = <Map<String, dynamic>>[];
    for (final it in items) {
      if (it.due <= 0) continue;
      rows.add({
        'workshop_id': ws,
        'lot_id': it.lotId,
        'worker_id': it.workerId,
        'pay_key': it.payKey,
        'kind': it.kind,
        'amount': it.due,
        'mode': mode.db,
        'slip_url': slipUrl,
        'note': note,
      });
    }
    if (rows.isNotEmpty) await sb.from('payments').insert(rows);
  }

  Future<List<Payment>> history() async {
    final rows = await sb.from('payments').select().order('paid_at', ascending: false);
    return (rows as List).map((e) => Payment.fromMap(e)).toList();
  }
}
