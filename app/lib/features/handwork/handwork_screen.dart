import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/core/i18n.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import '../../core/tokens.dart';
import '../../models/outside_work.dart';
import '../../models/shop.dart';
import '../../providers/providers.dart';
import '../common/widgets.dart';
import '../shop/shop_challan_screen.dart' show openSendToFactory;

String _dmy(DateTime? d) => d == null
    ? ''
    : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
String _money(num n) {
  final r = (n * 100).round() / 100;
  return r == r.roundToDouble() ? r.toStringAsFixed(0) : r.toStringAsFixed(2);
}

String _pieces(Map<String, int> m) =>
    m.entries.where((e) => e.value > 0).map((e) => '${e.key}: ${e.value}').join(', ');

/// Standalone Handwork / outside-job challans — a peer of Factory and Shop.
/// A challan is design-based and can be sent to several jobbers in sequence
/// (embroidery → handwork → …). It links automatically to a shop challan that
/// shares the same design number. Reference-only — never in pay.
class HandworkScreen extends ConsumerWidget {
  const HandworkScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(handworkProvider);
    final challans = ref.watch(shopChallansProvider).valueOrNull ?? const [];
    final addons = async.valueOrNull ?? const [];
    final assigned = {for (final a in addons) if (a.challanId != null) a.challanId};
    // Challans not yet assigned to factory or any jobber.
    final unassigned = challans
        .where((c) =>
            c.lotId == null &&
            c.jobType != 'factory' &&
            c.jobType != 'outside' &&
            !assigned.contains(c.id))
        .toList();
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Add-on work'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _create(context, ref),
        icon: const Icon(Icons.add),
        label: Text(tr(context, 'New (no challan)')),
      ),
      body: async.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: '$e', onRetry: () => ref.invalidate(handworkProvider)),
        data: (list) => ListView(
          padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.lg, Gap.lg, 90),
          children: [
            SectionTitle(tr(context, 'Challans to assign')),
            if (unassigned.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Gap.sm),
                child: Text(tr(context, 'No unassigned challans.'),
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
              )
            else
              for (final c in unassigned) _UnassignedCard(c),
            const VGap(Gap.lg),
            SectionTitle(tr(context, 'Outside / jobber work')),
            if (list.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Gap.sm),
                child: Text(tr(context, 'No add-on work yet.'),
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
              )
            else
              for (final w in list) _HandworkTile(w),
          ],
        ),
      ),
    );
  }

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final res = await showDialog<_LegResult>(
      context: context,
      builder: (_) => const _LegDialog(askDesign: true, title: 'New handwork challan'),
    );
    if (res == null) return;
    try {
      await ref.read(outsideWorkRepo).create(
            designNo: res.designNo,
            jobber: res.jobber,
            workType: res.workType,
            given: res.given,
            rate: res.rate,
            dateOut: res.date,
          );
      if (context.mounted) showSnack(context, tr(context, 'Handwork challan created'));
    } catch (e) {
      if (context.mounted) showSnack(context, '${tr(context, 'Could not save')}: $e', error: true);
    }
  }
}

/// An unassigned shop challan in the Add-on list: assign it to the factory or
/// send it out to a jobber / outside.
class _UnassignedCard extends ConsumerWidget {
  final RawChallan c;
  const _UnassignedCard(this.c);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(profileProvider).valueOrNull?.isAdmin ?? false;
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.sm),
      child: AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            '${tr(context, 'Ch')}. ${c.challanNo ?? '-'}  ·  ${tr(context, 'Design')} ${c.designNo?.isNotEmpty == true ? c.designNo : '-'}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const VGap(2),
          Text('${c.piecesSent} ${tr(context, 'pcs')}',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
          if (isAdmin) ...[
            const VGap(Gap.sm),
            Wrap(spacing: Gap.sm, runSpacing: Gap.sm, children: [
              FilledButton.icon(
                onPressed: () => openSendToFactory(context, ref, c),
                icon: const Icon(Icons.send_outlined, size: 18),
                label: Text(tr(context, 'Send to factory')),
              ),
              OutlinedButton.icon(
                onPressed: () => addChallanAddon(context, ref, challanId: c.id, designNo: c.designNo ?? ''),
                icon: const Icon(Icons.back_hand_outlined, size: 18),
                label: Text(tr(context, 'Add jobber / outside')),
              ),
            ]),
          ],
        ]),
      ),
    );
  }
}

class _HandworkTile extends ConsumerWidget {
  final OutsideWork w;
  const _HandworkTile(this.w);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final legs = w.effectiveLegs;
    final cur = w.currentLeg;
    final (statusText, statusColor) = w.isClosed
        ? (tr(context, 'Closed'), AppColors.success)
        : w.isOut
            ? ('${tr(context, 'With')} ${cur?.jobber ?? ''}', AppColors.warning)
            : ('${tr(context, 'Received from')} ${cur?.jobber ?? ''}', AppColors.primary);

    // Automatic link: shop challans that share this design number.
    final linked = w.designNo.isEmpty
        ? const <RawChallan>[]
        : (ref.watch(shopChallansProvider).valueOrNull ?? const [])
            .where((c) => (c.designNo ?? '').trim() == w.designNo.trim())
            .toList();

    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.md),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    w.designNo.isNotEmpty ? '${tr(context, 'Design')} ${w.designNo}' : tr(context, 'Handwork'),
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(statusText,
                      style: TextStyle(color: statusColor, fontWeight: FontWeight.w700, fontSize: 12)),
                ),
                IconButton(
                  tooltip: tr(context, 'Delete'),
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.danger),
                  onPressed: () => _delete(context, ref),
                ),
              ],
            ),
            if (linked.isNotEmpty) ...[
              const VGap(2),
              Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.link, size: 14, color: scheme.primary),
                const HGap(4),
                Expanded(
                  child: Text(
                    '${tr(context, 'Linked to challan')} ${linked.map((c) => c.challanNo ?? '–').join(', ')}',
                    style: TextStyle(color: scheme.primary, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              ]),
            ],
            const VGap(Gap.sm),
            // The jobber chain.
            for (int i = 0; i < legs.length; i++) _legRow(context, i + 1, legs[i]),
            const VGap(Gap.sm),
            ..._actions(context, ref),
          ],
        ),
      ),
    );
  }

  Widget _legRow(BuildContext context, int n, HandworkLeg leg) {
    final scheme = Theme.of(context).colorScheme;
    final title = [
      '$n. ${leg.jobber}',
      if (leg.workType.isNotEmpty) leg.workType,
    ].join('  ·  ');
    final line = leg.isReceived
        ? '${tr(context, 'sent')} ${leg.givenTotal} → ${tr(context, 'received')} ${leg.receivedTotal}'
        : '${tr(context, 'sent')} ${leg.givenTotal}  (${tr(context, 'out')})';
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
          Text(
            [
              line,
              if (leg.rate != null) '${tr(context, 'Rate')}: ₹${_money(leg.rate!)}',
              if (leg.dateOut != null) _dmy(leg.dateOut),
            ].join('  ·  '),
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
          ),
        ],
      ),
    );
  }

  List<Widget> _actions(BuildContext context, WidgetRef ref) {
    Widget wide(Widget child) => SizedBox(width: double.infinity, child: child);
    final out = <Widget>[];
    if (w.isOut) {
      out.add(wide(FilledButton.icon(
        onPressed: () => _receive(context, ref),
        icon: const Icon(Icons.inventory_2_outlined, size: 18),
        label: Text('${tr(context, 'Receive from')} ${w.currentLeg?.jobber ?? ''}'),
      )));
    } else if (w.awaitingNext) {
      out.add(wide(FilledButton.icon(
        onPressed: () => _forward(context, ref),
        icon: const Icon(Icons.send_outlined, size: 18),
        label: Text(tr(context, 'Send to next jobber')),
      )));
      out.add(const VGap(Gap.sm));
      out.add(wide(OutlinedButton.icon(
        onPressed: () => _complete(context, ref),
        icon: const Icon(Icons.check_circle_outline, size: 18),
        label: Text(tr(context, 'Mark complete')),
      )));
    }
    if (out.isNotEmpty) out.add(const VGap(Gap.sm));
    out.add(wide(OutlinedButton.icon(
      onPressed: () => shareHandworkPdf(context, ref, w),
      icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
      label: Text(tr(context, 'Share / print PDF')),
    )));
    return out;
  }

  Future<void> _receive(BuildContext context, WidgetRef ref) async {
    final cur = w.currentLeg;
    if (cur == null) return;
    final received = await showDialog<Map<String, int>>(
      context: context,
      builder: (_) => _ReceiveDialog(given: cur.given),
    );
    if (received == null) return;
    final legs = [...w.effectiveLegs];
    legs[legs.length - 1] = legs.last.copyWith(received: received, receivedAt: DateTime.now());
    await _save(context, ref, legs, msg: tr(context, 'Received'));
  }

  Future<void> _forward(BuildContext context, WidgetRef ref) async {
    final cur = w.currentLeg;
    final res = await showDialog<_LegResult>(
      context: context,
      builder: (_) => _LegDialog(
        title: 'Send to next jobber',
        prefill: cur?.received,
      ),
    );
    if (res == null) return;
    final legs = [
      ...w.effectiveLegs,
      HandworkLeg(
        jobber: res.jobber,
        workType: res.workType,
        given: res.given,
        rate: res.rate,
        dateOut: res.date,
      ),
    ];
    await _save(context, ref, legs, msg: tr(context, 'Sent to the next jobber'));
  }

  Future<void> _complete(BuildContext context, WidgetRef ref) async {
    await _save(context, ref, w.effectiveLegs, closed: true, msg: tr(context, 'Challan completed'));
  }

  Future<void> _save(BuildContext context, WidgetRef ref, List<HandworkLeg> legs,
      {bool? closed, required String msg}) async {
    try {
      await ref.read(outsideWorkRepo).updateLegs(w.id, [for (final l in legs) l.toMap()], closed: closed);
      if (context.mounted) showSnack(context, msg);
    } catch (e) {
      if (context.mounted) showSnack(context, '${tr(context, 'Could not save')}: $e', error: true);
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(tr(context, 'Delete handwork challan?')),
        content: Text(tr(context, 'This permanently removes this handwork challan. It cannot be undone.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr(context, 'Cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr(context, 'Delete')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(outsideWorkRepo).delete(w.id);
      if (context.mounted) showSnack(context, tr(context, 'Handwork challan deleted'));
    } catch (e) {
      if (context.mounted) showSnack(context, '${tr(context, 'Could not delete')}: $e', error: true);
    }
  }
}

// ----------------------------------------------------------- leg form dialog
class _LegResult {
  final String designNo;
  final String jobber;
  final String workType;
  final Map<String, int> given;
  final num? rate;
  final DateTime date;
  _LegResult(this.designNo, this.jobber, this.workType, this.given, this.rate, this.date);
}

class _LegDialog extends StatefulWidget {
  final bool askDesign;
  final String title;
  final Map<String, int>? prefill; // colour -> pieces to pre-fill (forward)
  const _LegDialog({this.askDesign = false, required this.title, this.prefill});
  @override
  State<_LegDialog> createState() => _LegDialogState();
}

class _LegDialogState extends State<_LegDialog> {
  final _design = TextEditingController();
  final _jobber = TextEditingController();
  final _workType = TextEditingController();
  final _rate = TextEditingController();
  DateTime _date = DateTime.now();
  late final List<(TextEditingController, TextEditingController)> _rows;

  @override
  void initState() {
    super.initState();
    final pre = widget.prefill?.entries.where((e) => e.value > 0).toList() ?? [];
    if (pre.isNotEmpty) {
      _rows = [for (final e in pre) (TextEditingController(text: e.key), TextEditingController(text: '${e.value}'))];
    } else {
      _rows = [
        (TextEditingController(), TextEditingController()),
        (TextEditingController(), TextEditingController()),
      ];
    }
  }

  @override
  void dispose() {
    _design.dispose();
    _jobber.dispose();
    _workType.dispose();
    _rate.dispose();
    for (final r in _rows) {
      r.$1.dispose();
      r.$2.dispose();
    }
    super.dispose();
  }

  Map<String, int> get _given {
    final m = <String, int>{};
    for (final r in _rows) {
      final c = r.$1.text.trim();
      final q = int.tryParse(r.$2.text.trim()) ?? 0;
      if (c.isNotEmpty && q > 0) m[c] = (m[c] ?? 0) + q;
    }
    return m;
  }

  @override
  Widget build(BuildContext context) {
    final given = _given;
    final total = given.values.fold<int>(0, (a, b) => a + b);
    final valid = _jobber.text.trim().isNotEmpty && total > 0;
    return AlertDialog(
      title: Text(tr(context, widget.title)),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.askDesign) ...[
                TextField(
                  controller: _design,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                      labelText: tr(context, 'Design number'), border: const OutlineInputBorder()),
                ),
                const VGap(Gap.sm),
              ],
              TextField(
                controller: _jobber,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                    labelText: tr(context, 'Jobber / party name'), border: const OutlineInputBorder()),
                onChanged: (_) => setState(() {}),
              ),
              const VGap(Gap.sm),
              TextField(
                controller: _workType,
                decoration: InputDecoration(
                    labelText: tr(context, 'Work type (optional)'),
                    hintText: tr(context, 'Embroidery, handwork, computer…'),
                    border: const OutlineInputBorder()),
              ),
              const VGap(Gap.md),
              Text(tr(context, 'Pieces given, per colour'),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              for (int i = 0; i < _rows.length; i++)
                Padding(
                  padding: const EdgeInsets.only(top: Gap.xs),
                  child: Row(children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: _rows[i].$1,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                            labelText: tr(context, 'Colour'), border: const OutlineInputBorder(), isDense: true),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const HGap(Gap.sm),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _rows[i].$2,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: InputDecoration(
                            labelText: tr(context, 'Pieces'), border: const OutlineInputBorder(), isDense: true),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ]),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () =>
                      setState(() => _rows.add((TextEditingController(), TextEditingController()))),
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(tr(context, 'Add colour')),
                ),
              ),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _rate,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
                    decoration: InputDecoration(
                        labelText: tr(context, 'Rate (optional)'), border: const OutlineInputBorder()),
                  ),
                ),
                const HGap(Gap.sm),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _date,
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (d != null) setState(() => _date = d);
                    },
                    icon: const Icon(Icons.calendar_today_outlined, size: 18),
                    label: Text(_dmy(_date)),
                  ),
                ),
              ]),
              const VGap(Gap.sm),
              Text('${tr(context, 'Total')}: $total', style: const TextStyle(fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr(context, 'Cancel'))),
        FilledButton(
          onPressed: valid
              ? () => Navigator.pop(
                    context,
                    _LegResult(
                      _design.text.trim(),
                      _jobber.text.trim(),
                      _workType.text.trim(),
                      given,
                      num.tryParse(_rate.text.trim()),
                      _date,
                    ),
                  )
              : null,
          child: Text(tr(context, 'Save')),
        ),
      ],
    );
  }
}

// -------------------------------------------------------------- receive dialog
class _ReceiveDialog extends StatefulWidget {
  final Map<String, int> given;
  const _ReceiveDialog({required this.given});
  @override
  State<_ReceiveDialog> createState() => _ReceiveDialogState();
}

class _ReceiveDialogState extends State<_ReceiveDialog> {
  late final Map<String, TextEditingController> _qty = {
    for (final e in widget.given.entries) e.key: TextEditingController(text: '${e.value}'),
  };

  @override
  void dispose() {
    for (final c in _qty.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final received = {
      for (final e in _qty.entries) e.key: int.tryParse(e.value.text.trim()) ?? 0,
    };
    final total = received.values.fold<int>(0, (a, b) => a + b);
    return AlertDialog(
      title: Text(tr(context, 'Receive back')),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(tr(context, 'Pieces received, per colour'),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              for (final c in widget.given.keys)
                Padding(
                  padding: const EdgeInsets.only(top: Gap.xs),
                  child: Row(children: [
                    Expanded(flex: 2, child: Text('$c  (${tr(context, 'of')} ${widget.given[c] ?? 0})')),
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: _qty[c],
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ]),
                ),
              const VGap(Gap.sm),
              Text('${tr(context, 'Total')}: $total', style: const TextStyle(fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr(context, 'Cancel'))),
        FilledButton(
          onPressed: () => Navigator.pop(
              context, {for (final e in received.entries) if (e.value > 0) e.key: e.value}),
          child: Text(tr(context, 'Save')),
        ),
      ],
    );
  }
}

/// Open the "add jobber / outside work" dialog for a shop challan (an add-on).
/// Creates an outside_work row linked to that challan and its design number.
Future<void> addChallanAddon(BuildContext context, WidgetRef ref,
    {required String challanId, required String designNo}) async {
  final res = await showDialog<_LegResult>(
    context: context,
    builder: (_) => const _LegDialog(askDesign: false, title: 'Add jobber / outside work'),
  );
  if (res == null) return;
  try {
    await ref.read(outsideWorkRepo).create(
          challanId: challanId,
          designNo: designNo,
          jobber: res.jobber,
          workType: res.workType,
          given: res.given,
          rate: res.rate,
          dateOut: res.date,
        );
    if (context.mounted) showSnack(context, tr(context, 'Add-on work added'));
  } catch (e) {
    if (context.mounted) showSnack(context, '${tr(context, 'Could not save')}: $e', error: true);
  }
}

// ------------------------------------------------------------------------ PDF
/// Build + share a handwork challan PDF (firm letterhead + the jobber chain).
Future<void> shareHandworkPdf(BuildContext context, WidgetRef ref, OutsideWork w) async {
  try {
    ShopSettings? s;
    try {
      s = await ref.read(shopRepo).settings();
    } catch (_) {}
    final bytes = await _buildHandworkPdf(w, s);
    final dir = Directory.systemTemp;
    final safe = (w.designNo.isEmpty ? w.id : w.designNo).replaceAll(RegExp(r'[^\w-]'), '');
    final file = File('${dir.path}/Handwork-$safe.pdf');
    await file.writeAsBytes(bytes);
    await Share.shareXFiles([XFile(file.path)], subject: 'Handwork ${w.designNo}');
  } catch (e) {
    if (context.mounted) {
      showSnack(context, '${tr(context, 'Could not create the PDF')}: $e', error: true);
    }
  }
}

Future<List<int>> _buildHandworkPdf(OutsideWork w, ShopSettings? s) async {
  final doc = pw.Document();
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a5,
      build: (ctx) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          if (s != null && s.firm.isNotEmpty) ...[
            pw.Text(s.firm, style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
            if (s.address.isNotEmpty) pw.Text(s.address, style: const pw.TextStyle(fontSize: 9)),
            pw.Text(
                [
                  if (s.firmGst.isNotEmpty) 'GST: ${s.firmGst}',
                  if (s.firmMobile.isNotEmpty) 'Mob: ${s.firmMobile}',
                ].join('   '),
                style: const pw.TextStyle(fontSize: 9)),
            pw.Divider(),
          ],
          pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
            pw.Text('Handwork Challan',
                style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
            if (w.designNo.isNotEmpty) pw.Text('Design: ${w.designNo}'),
          ]),
          pw.SizedBox(height: 8),
          pw.Table.fromTextArray(
            headers: ['#', 'Jobber', 'Work', 'Sent', 'Received', 'Rate'],
            data: [
              for (int i = 0; i < w.effectiveLegs.length; i++)
                [
                  '${i + 1}',
                  w.effectiveLegs[i].jobber,
                  w.effectiveLegs[i].workType,
                  _pieces(w.effectiveLegs[i].given),
                  w.effectiveLegs[i].isReceived ? _pieces(w.effectiveLegs[i].received) : '-',
                  w.effectiveLegs[i].rate == null ? '-' : _money(w.effectiveLegs[i].rate!),
                ],
            ],
            cellStyle: const pw.TextStyle(fontSize: 9),
            headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
            cellAlignment: pw.Alignment.centerLeft,
          ),
          pw.SizedBox(height: 8),
          pw.Text(w.isClosed ? 'Status: Completed' : 'Status: In progress',
              style: const pw.TextStyle(fontSize: 10)),
          if (w.note != null && w.note!.isNotEmpty) ...[
            pw.SizedBox(height: 6),
            pw.Text('Note: ${w.note}', style: const pw.TextStyle(fontSize: 9)),
          ],
        ],
      ),
    ),
  );
  return doc.save();
}
