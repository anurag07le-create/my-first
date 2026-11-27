import '../core/format.dart';
import '../core/stages.dart';
import '../core/supabase.dart';
import '../models/enums.dart';
import '../models/lot.dart';
import '../models/worker.dart';
import 'payments_repo.dart';

typedef ReportInfo = ({String key, String title, String desc});

/// Builds CSV-ready tables for the admin Reports screen.
class ReportsRepo {
  static const List<ReportInfo> reports = [
    (key: 'lots', title: 'Lots', desc: 'All lots with design, colours, pieces, invoice and status.'),
    (key: 'jobs', title: 'Jobs', desc: 'Every line of every lot with department, person and status.'),
    (key: 'payments', title: 'Payments', desc: 'Amount earned, paid and due per person and lot.'),
    (key: 'shortages', title: 'Shortages', desc: 'Pieces given vs received at each stage, with reasons.'),
    (key: 'people', title: 'People', desc: 'Workers with mobile numbers and work types.'),
    (key: 'activity', title: 'Activity', desc: 'Lot event log (non-financial events).'),
  ];

  Future<List<Map<String, dynamic>>> _all(String table, {String cols = '*'}) async {
    final r = await sb.from(table).select(cols) as List;
    return r.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<List<List<String>>> rows(String key) async {
    switch (key) {
      case 'lots':
        return _lots();
      case 'jobs':
        return _jobs();
      case 'payments':
        return _payments();
      case 'shortages':
        return _shortages();
      case 'people':
        return _people();
      case 'activity':
        return _activity();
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
          '${i.amount}',
          '${i.paid}',
          '${i.due}',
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

  Future<List<List<String>>> _people() async {
    final ws = (await _workers()).values.toList()..sort((a, b) => a.fullName.compareTo(b.fullName));
    return [
      ['Name', 'Mobile', 'Types'],
      for (final w in ws) [w.fullName, w.mobile, w.types.map((t) => t.label).join(', ')],
    ];
  }

  Future<List<List<String>>> _activity() async {
    final lots = {for (final l in await _lotList()) l.id: l};
    final r = await sb.from('activity_log').select().eq('is_fin', false).order('created_at', ascending: false)
        as List;
    return [
      ['Date', 'Lot', 'Event'],
      for (final e in r)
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
