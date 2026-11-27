import '../core/format.dart';
import '../core/stages.dart';
import '../core/supabase.dart';
import '../models/enums.dart';
import '../models/lot.dart';
import '../models/pattern.dart';
import '../models/payment.dart';
import '../models/worker.dart';
import 'payments_repo.dart';

typedef ReportInfo = ({String key, String title, String desc});

/// Builds CSV-ready tables for the admin Reports screen.
class ReportsRepo {
  static const List<ReportInfo> reports = [
    (key: 'lots', title: 'All lots', desc: 'All lots with design, colours, pieces, invoice and status.'),
    (key: 'jobs', title: 'Jobs', desc: 'Every line of every lot with department, person and status.'),
    (key: 'jobs_person', title: 'Jobs by person', desc: 'Work done by each person, lot by lot, with pieces and status.'),
    (key: 'shortages', title: 'Shortages & reasons', desc: 'Pieces given vs received at each stage, with reasons.'),
    (key: 'rates', title: 'Rates per lot', desc: 'Cutting, stitching, trimming and ironing rates for tops and pants on each lot.'),
    (key: 'patterns', title: 'Rate patterns', desc: 'Saved rate patterns with every per-piece rate.'),
    (key: 'payments', title: 'Payments (paid & due)', desc: 'Amount earned, paid and due per person and lot.'),
    (key: 'summary', title: 'Summary by person', desc: 'Per person: lots, pieces, total earned, paid and due.'),
    (key: 'pay_history', title: 'Payment history', desc: 'Every payment made, with date, mode and note. Uses the date range.'),
    (key: 'performance', title: 'Worker performance', desc: 'Per worker: lots, pieces by stage, shortages, defect rate, earnings'),
    (key: 'people', title: 'People directory', desc: 'Workers with mobile numbers and work types.'),
    (key: 'activity', title: 'Activity log', desc: 'Lot event log (non-financial events). Uses the date range.'),
  ];

  /// Report keys grouped for display.
  static const List<({String title, List<String> keys})> groups = [
    (title: 'Production', keys: ['lots', 'jobs', 'jobs_person', 'shortages', 'performance', 'activity']),
    (title: 'Money', keys: ['rates', 'patterns', 'payments', 'summary', 'pay_history']),
    (title: 'People', keys: ['people']),
  ];

  /// Reports whose rows honour the from/to date range.
  static const Set<String> timeBased = {'pay_history', 'activity'};

  Future<List<Map<String, dynamic>>> _all(String table, {String cols = '*'}) async {
    final r = await sb.from(table).select(cols) as List;
    return r.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  /// Inclusive date-range check on local calendar days.
  bool _inRange(DateTime? t, DateTime? from, DateTime? to) {
    if (from == null && to == null) return true;
    if (t == null) return false;
    final l = t.toLocal();
    if (from != null && l.isBefore(DateTime(from.year, from.month, from.day))) return false;
    if (to != null && !l.isBefore(DateTime(to.year, to.month, to.day).add(const Duration(days: 1)))) {
      return false;
    }
    return true;
  }

  String _n(num v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(2);

  Future<List<List<String>>> rows(String key, {DateTime? from, DateTime? to}) async {
    switch (key) {
      case 'lots':
        return _lots();
      case 'jobs':
        return _jobs();
      case 'jobs_person':
        return _jobsByPerson();
      case 'rates':
        return _rates();
      case 'patterns':
        return _patterns();
      case 'payments':
        return _payments();
      case 'summary':
        return _summary();
      case 'pay_history':
        return _payHistory(from, to);
      case 'shortages':
        return _shortages();
      case 'performance':
        return _performance();
      case 'people':
        return _people();
      case 'activity':
        return _activity(from, to);
    }
    throw ArgumentError('Unknown report: $key');
  }

  Future<Map<String, Worker>> _workers() async =>
      {for (final m in await _all('workers')) m['id'] as String: Worker.fromMap(m)};

  Future<List<Lot>> _lotList() async => (await _all('lots')).map(Lot.fromMap).toList();

  Future<List<List<String>>> _lots() async {
    final lots = await _lotList();
    final lines = (await _all('lot_lines')).map(LotLine.fromMap).toList();
    final pieces = <String, int>{};
    for (final l in lines) {
      pieces[l.lotId] = (pieces[l.lotId] ?? 0) + l.qty;
    }
    lots.sort((a, b) => a.lotNo.compareTo(b.lotNo));
    return [
      ['Lot', 'Created', 'Challan', 'Design', 'Colours', 'Pieces', 'Invoice', 'Status'],
      for (final l in lots)
        [
          lotLabel(l.lotNo),
          dateOnly(l.createdAt),
          l.challanNo,
          l.designNo,
          l.colours.join(' / '),
          '${pieces[l.id] ?? 0}',
          l.invoiceNo ?? '',
          l.isClosed ? 'Closed' : (l.invoiceNo != null && l.invoiceNo!.isNotEmpty ? 'Invoiced' : 'Open'),
        ],
    ];
  }

  Future<List<List<String>>> _jobs() async {
    final lots = {for (final l in await _lotList()) l.id: l};
    final groups = {
      for (final g in await _all('lot_groups')) g['id'] as String: LotGroup.fromMap(g),
    };
    final lines = (await _all('lot_lines')).map(LotLine.fromMap).toList();
    final workers = await _workers();
    String wn(String? id) => id == null ? '' : (workers[id]?.fullName ?? '');
    lines.sort((a, b) {
      final la = lots[a.lotId]?.lotNo ?? 0, lb = lots[b.lotId]?.lotNo ?? 0;
      return la != lb ? la.compareTo(lb) : a.idx.compareTo(b.idx);
    });
    return [
      ['Lot', 'Design', 'Colour', 'Type', 'Size', 'Department', 'Person', 'Pieces', 'Status'],
      for (final l in lines)
        [
          lotLabel(lots[l.lotId]?.lotNo ?? 0),
          lots[l.lotId]?.designNo ?? '',
          groups[l.groupId]?.colour ?? '',
          groups[l.groupId]?.type.label ?? '',
          l.size,
          switch (l.stage) { 0 || 1 => 'Stitching', 2 => 'QC', 3 => 'Trimming', _ => 'Packing' },
          wn(l.stage >= 4 ? l.packerId : (l.stage == 3 ? l.trimmerId : l.jobberId)),
          '${l.effectiveQty}',
          Stage.label(l.stage),
        ],
    ];
  }

  Future<List<List<String>>> _jobsByPerson() async {
    final lots = {for (final l in await _lotList()) l.id: l};
    final groups = {
      for (final g in await _all('lot_groups')) g['id'] as String: LotGroup.fromMap(g),
    };
    final lines = (await _all('lot_lines')).map(LotLine.fromMap).toList();
    final workers = await _workers();
    final out = <List<String>>[];
    void add(String? wid, String work, LotLine l, int pcs) {
      if (wid == null) return;
      out.add([
        workers[wid]?.fullName ?? '',
        work,
        lotLabel(lots[l.lotId]?.lotNo ?? 0),
        lots[l.lotId]?.designNo ?? '',
        groups[l.groupId]?.colour ?? '',
        groups[l.groupId]?.type.label ?? '',
        l.size,
        '$pcs',
        Stage.label(l.stage),
      ]);
    }

    for (final l in lines) {
      add(l.jobberId, 'Stitching', l, l.qty);
      add(l.qcBy, 'QC', l, l.q2);
      add(l.trimmerId, 'Thread trimming', l, l.q2);
      add(l.packerId, 'Ironing & packing', l, l.q3);
    }
    out.sort((a, b) {
      final c = a[0].compareTo(b[0]);
      if (c != 0) return c;
      return a[2] != b[2] ? a[2].compareTo(b[2]) : a[1].compareTo(b[1]);
    });
    return [
      ['Person', 'Work', 'Lot', 'Design', 'Colour', 'Type', 'Size', 'Pieces', 'Status'],
      ...out,
    ];
  }

  static const List<List<String>> _rateCols = [
    ['cut_top', 'Cut top'],
    ['cut_pant', 'Cut pant'],
    ['stitch_top', 'Stitch top'],
    ['stitch_pant', 'Stitch pant'],
    ['trim_top', 'Trim top'],
    ['trim_pant', 'Trim pant'],
    ['iron_top', 'Iron top'],
    ['iron_pant', 'Iron pant'],
  ];

  Future<List<List<String>>> _rates() async {
    final lots = await _lotList();
    lots.sort((a, b) => a.lotNo.compareTo(b.lotNo));
    return [
      ['Lot', 'Design', for (final c in _rateCols) c[1]],
      for (final l in lots)
        [lotLabel(l.lotNo), l.designNo, for (final c in _rateCols) _n(l.rates[c[0]] ?? 0)],
    ];
  }

  Future<List<List<String>>> _patterns() async {
    final ps = (await _all('patterns')).map(RatePattern.fromMap).toList();
    ps.sort((a, b) => a.name.compareTo(b.name));
    return [
      ['Pattern', for (final c in _rateCols) c[1]],
      for (final p in ps) [p.name, for (final c in _rateCols) _n(p.rates[c[0]] ?? 0)],
    ];
  }

  Future<List<List<String>>> _payments() async {
    final items = await PaymentsRepo().computeDues();
    items.sort((a, b) {
      final c = a.payeeName.compareTo(b.payeeName);
      return c != 0 ? c : a.lotNo.compareTo(b.lotNo);
    });
    return [
      ['Person', 'Work', 'Lot', 'Pieces', 'Amount', 'Paid', 'Due'],
      for (final i in items)
        [
          i.payeeName,
          i.kind,
          lotLabel(i.lotNo),
          '${i.pieces}',
          _n(i.amount),
          _n(i.paid),
          _n(i.due),
        ],
    ];
  }

  Future<List<List<String>>> _summary() async {
    final items = await PaymentsRepo().computeDues();
    final by = <String, List<PayItem>>{};
    for (final i in items) {
      (by[i.payeeName] ??= []).add(i);
    }
    final names = by.keys.toList()..sort();
    return [
      ['Person', 'Lots', 'Pieces', 'Total', 'Paid', 'Due'],
      for (final n in names)
        [
          n,
          '${by[n]!.map((i) => i.lotId).toSet().length}',
          '${by[n]!.fold<int>(0, (a, i) => a + i.pieces)}',
          _n(by[n]!.fold<num>(0, (a, i) => a + i.amount)),
          _n(by[n]!.fold<num>(0, (a, i) => a + i.paid)),
          _n(by[n]!.fold<num>(0, (a, i) => a + i.due)),
        ],
    ];
  }

  Future<List<List<String>>> _payHistory(DateTime? from, DateTime? to) async {
    final lots = {for (final l in await _lotList()) l.id: l};
    final workers = await _workers();
    final pays = (await _all('payments'))
        .map(Payment.fromMap)
        .where((p) => _inRange(p.paidAt, from, to))
        .toList();
    pays.sort((a, b) => (b.paidAt ?? DateTime(0)).compareTo(a.paidAt ?? DateTime(0)));
    return [
      ['Date', 'Person', 'Lot', 'Work', 'Amount', 'Mode', 'Note'],
      for (final p in pays)
        [
          dateShort(p.paidAt),
          p.workerId == null ? '' : (workers[p.workerId]?.fullName ?? ''),
          p.lotId == null ? '' : lotLabel(lots[p.lotId]?.lotNo ?? 0),
          p.kind,
          _n(p.amount),
          p.mode.label,
          p.note ?? '',
        ],
    ];
  }

  Future<List<List<String>>> _shortages() async {
    final lots = {for (final l in await _lotList()) l.id: l};
    final lines = (await _all('lot_lines')).map(LotLine.fromMap).toList();
    final workers = await _workers();
    String wn(String? id) => id == null ? '' : (workers[id]?.fullName ?? '');
    final out = <List<String>>[
      ['Lot', 'Stage', 'Size', 'Given', 'Received', 'Short', 'Reason', 'Person'],
    ];
    void add(LotLine l, String stage, int given, int? recv, String? reason, String? person) {
      if (recv == null || recv >= given) return;
      out.add([
        lotLabel(lots[l.lotId]?.lotNo ?? 0),
        stage,
        l.size,
        '$given',
        '$recv',
        '${given - recv}',
        reason ?? '',
        wn(person),
      ]);
    }

    for (final l in lines) {
      add(l, 'Stitching', l.qty, l.recvStitch, l.reasonStitch, l.jobberId);
      add(l, 'Thread trimming', l.q2, l.recvTrim, l.reasonTrim, l.trimmerId);
      add(l, 'Ironing & packing', l.q3, l.recvIron, l.reasonIron, l.packerId);
    }
    return out;
  }

  Future<List<List<String>>> _performance() async {
    final workers = await _workers();
    final lines = (await _all('lot_lines')).map(LotLine.fromMap).toList();
    final dues = await PaymentsRepo().computeDues();

    final lotsBy = <String, Set<String>>{};
    final stitched = <String, int>{};
    final qcd = <String, int>{};
    final trimmed = <String, int>{};
    final packed = <String, int>{};
    final shortage = <String, int>{};
    final handled = <String, int>{};
    final earned = <String, num>{};

    void touch(String wid, LotLine l) => (lotsBy[wid] ??= <String>{}).add(l.lotId);
    void inc(Map<String, int> m, String wid, int v) => m[wid] = (m[wid] ?? 0) + v;

    for (final l in lines) {
      final j = l.jobberId;
      if (j != null) {
        touch(j, l);
        inc(handled, j, l.qty);
        inc(shortage, j, l.shortStitch);
        if (l.stage >= 2) inc(stitched, j, l.q2);
      }
      final q = l.qcBy;
      if (q != null) {
        touch(q, l);
        if (l.stage >= 3) inc(qcd, q, l.q2);
      }
      final t = l.trimmerId;
      if (t != null) {
        touch(t, l);
        inc(handled, t, l.q2);
        if (l.recvTrim != null && l.recvTrim! < l.q2) inc(shortage, t, l.q2 - l.recvTrim!);
        if (l.stage >= 4) inc(trimmed, t, l.q3);
      }
      final p = l.packerId;
      if (p != null) {
        touch(p, l);
        inc(handled, p, l.q3);
        if (l.recvIron != null && l.recvIron! < l.q3) inc(shortage, p, l.q3 - l.recvIron!);
        if (l.stage >= 5) inc(packed, p, l.q4);
      }
    }
    for (final d in dues) {
      earned[d.workerId] = (earned[d.workerId] ?? 0) + d.amount;
      (lotsBy[d.workerId] ??= <String>{}).add(d.lotId);
    }

    final ids = {...lotsBy.keys, ...earned.keys}.where(workers.containsKey).toList()
      ..sort((a, b) => workers[a]!.fullName.compareTo(workers[b]!.fullName));
    return [
      [
        'Person', 'Role(s)', 'Lots worked', 'Pieces stitched', "Pieces QC'd", 'Pieces trimmed',
        'Pieces packed', 'Shortage pieces', 'Defect rate %', 'Amount earned',
      ],
      for (final id in ids)
        [
          workers[id]!.fullName,
          workers[id]!.types.map((t) => t.label).join(', '),
          '${lotsBy[id]?.length ?? 0}',
          '${stitched[id] ?? 0}',
          '${qcd[id] ?? 0}',
          '${trimmed[id] ?? 0}',
          '${packed[id] ?? 0}',
          '${shortage[id] ?? 0}',
          (handled[id] ?? 0) > 0
              ? ((shortage[id] ?? 0) * 100 / handled[id]!).toStringAsFixed(1)
              : '0.0',
          _n(earned[id] ?? 0),
        ],
    ];
  }

  Future<List<List<String>>> _people() async {
    final ws = (await _workers()).values.toList()..sort((a, b) => a.fullName.compareTo(b.fullName));
    return [
      ['Name', 'Mobile', 'Types'],
      for (final w in ws) [w.fullName, w.mobile, w.types.map((t) => t.label).join(', ')],
    ];
  }

  Future<List<List<String>>> _activity(DateTime? from, DateTime? to) async {
    final lots = {for (final l in await _lotList()) l.id: l};
    final r = await sb.from('activity_log').select().eq('is_fin', false).order('created_at', ascending: false)
        as List;
    return [
      ['Date', 'Lot', 'Event'],
      for (final e in r.where((e) => _inRange(asDate(e['created_at']), from, to)))
        [
          dateShort(asDate(e['created_at'])),
          e['lot_id'] == null ? '' : lotLabel(lots[e['lot_id']]?.lotNo ?? 0),
          '${e['event'] ?? ''}',
        ],
    ];
  }

  /// CSV text with UTF-8 BOM (so Excel reads Indian names correctly).
  String toCsv(List<List<String>> rows) {
    String q(String s) =>
        (s.contains(',') || s.contains('"') || s.contains('\n') || s.contains('\r'))
            ? '"${s.replaceAll('"', '""')}"'
            : s;
    return '﻿${rows.map((r) => r.map(q).join(',')).join('\r\n')}';
  }
}
