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

String _dmy(DateTime? d) => d == null
    ? ''
    : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
String _money(num n) {
  final r = (n * 100).round() / 100;
  return r == r.roundToDouble() ? r.toStringAsFixed(0) : r.toStringAsFixed(2);
}

/// Standalone Handwork / outside-job challans: a peer of Factory and Shop.
/// Create a design-based challan (design no, jobber, pieces per colour, rate),
/// send it, receive it back (which closes it), print it, and later link it to a
/// shop challan. Reference-only — never in pay.
class HandworkScreen extends ConsumerWidget {
  const HandworkScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(handworkProvider);
    final canSwitch = ref.watch(profileProvider).valueOrNull?.hasBothSides ?? false;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(context, 'Handwork')),
        actions: [
          if (canSwitch)
            IconButton(
              tooltip: tr(context, 'Switch section'),
              icon: const Icon(Icons.swap_horiz),
              onPressed: () => ref.read(sideProvider.notifier).state = null,
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _create(context, ref),
        icon: const Icon(Icons.add),
        label: Text(tr(context, 'New challan')),
      ),
      body: async.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: '$e', onRetry: () => ref.invalidate(handworkProvider)),
        data: (list) => list.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(Gap.xl),
                  child: Text(tr(context, 'No handwork challans yet. Tap “New challan”.'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.all(Gap.lg),
                itemCount: list.length,
                itemBuilder: (_, i) => _HandworkTile(list[i]),
              ),
      ),
    );
  }

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final draft = await showDialog<_HwDraft>(
      context: context,
      builder: (_) => const _HandworkDialog(),
    );
    if (draft == null) return;
    try {
      await ref.read(outsideWorkRepo).create(
            designNo: draft.designNo,
            party: draft.party,
            workType: draft.workType,
            given: draft.given,
            rate: draft.rate,
            note: draft.note,
            dateOut: draft.date,
          );
      if (context.mounted) showSnack(context, tr(context, 'Handwork challan created'));
    } catch (e) {
      if (context.mounted) showSnack(context, '${tr(context, 'Could not save')}: $e', error: true);
    }
  }
}

class _HandworkTile extends ConsumerWidget {
  final OutsideWork w;
  const _HandworkTile(this.w);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final closed = w.isClosed;
    final title = [
      if (w.designNo.isNotEmpty) '${tr(context, 'Design')} ${w.designNo}',
      if (w.party.isNotEmpty) w.party,
    ].join('  ·  ');
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.md),
      child: AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title.isEmpty ? tr(context, 'Handwork') : title,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: (closed ? AppColors.success : AppColors.warning).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(closed ? tr(context, 'Closed') : tr(context, 'Open'),
                    style: TextStyle(
                        color: closed ? AppColors.success : AppColors.warning,
                        fontWeight: FontWeight.w700,
                        fontSize: 12)),
              ),
              IconButton(
                tooltip: tr(context, 'Delete'),
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.danger),
                onPressed: () => _delete(context, ref),
              ),
            ],
          ),
          if (w.workType.isNotEmpty) ...[
            const VGap(2),
            Text(w.workType, style: TextStyle(color: scheme.onSurfaceVariant)),
          ],
          const VGap(Gap.sm),
          Wrap(spacing: Gap.lg, runSpacing: 4, children: [
            _kv(context, 'Sent', '${w.givenTotal}'),
            if (closed) _kv(context, 'Received', '${w.receivedTotal}'),
            if (w.rate != null) _kv(context, 'Rate', '₹${_money(w.rate!)}'),
            if (w.dateOut != null) _kv(context, 'Date', _dmy(w.dateOut)),
          ]),
          const VGap(Gap.sm),
          Text(_piecesLine(context, w.given, w.received),
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13)),
          const VGap(Gap.sm),
          if (!closed)
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => _receive(context, ref),
                icon: const Icon(Icons.inventory_2_outlined, size: 18),
                label: Text(tr(context, 'Receive goods back')),
              ),
            ),
          if (!closed) const VGap(Gap.sm),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => shareHandworkPdf(context, ref, w),
              icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
              label: Text(tr(context, 'Share / print PDF')),
            ),
          ),
        ],
      ),
    ));
  }

  Widget _kv(BuildContext context, String k, String v) => RichText(
        text: TextSpan(
          style: DefaultTextStyle.of(context).style,
          children: [
            TextSpan(
                text: '${tr(context, k)}: ',
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            TextSpan(text: v, style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      );

  String _piecesLine(BuildContext context, Map<String, int> given, Map<String, int> recv) {
    final parts = <String>[];
    for (final e in given.entries) {
      if (e.value <= 0) continue;
      final r = recv[e.key] ?? 0;
      parts.add(recv.isEmpty ? '${e.key}: ${e.value}' : '${e.key}: ${e.value}→$r');
    }
    return parts.join(',  ');
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(tr(context, 'Delete handwork challan?')),
        content: Text(tr(context,
            'This permanently removes this handwork challan. It cannot be undone.')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false), child: Text(tr(context, 'Cancel'))),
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

  Future<void> _receive(BuildContext context, WidgetRef ref) async {
    final received = await showDialog<Map<String, int>>(
      context: context,
      builder: (_) => _HwReceiveDialog(given: w.given),
    );
    if (received == null) return;
    try {
      await ref.read(outsideWorkRepo).receiveBack(w.id, received);
      if (context.mounted) showSnack(context, tr(context, 'Challan closed'));
    } catch (e) {
      if (context.mounted) showSnack(context, '${tr(context, 'Could not save')}: $e', error: true);
    }
  }
}

// --------------------------------------------------------------- create dialog
class _HwDraft {
  final String designNo;
  final String party;
  final String workType;
  final Map<String, int> given;
  final num? rate;
  final String? note;
  final DateTime date;
  _HwDraft({
    required this.designNo,
    required this.party,
    required this.workType,
    required this.given,
    this.rate,
    this.note,
    required this.date,
  });
}

class _HandworkDialog extends StatefulWidget {
  const _HandworkDialog();
  @override
  State<_HandworkDialog> createState() => _HandworkDialogState();
}

class _HandworkDialogState extends State<_HandworkDialog> {
  final _design = TextEditingController();
  final _party = TextEditingController();
  final _workType = TextEditingController();
  final _rate = TextEditingController();
  final _note = TextEditingController();
  DateTime _date = DateTime.now();
  // Dynamic colour rows the user adds (colour name + pieces).
  final List<(TextEditingController, TextEditingController)> _rows = [
    (TextEditingController(), TextEditingController()),
    (TextEditingController(), TextEditingController()),
  ];

  @override
  void dispose() {
    _design.dispose();
    _party.dispose();
    _workType.dispose();
    _rate.dispose();
    _note.dispose();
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
    final valid = _party.text.trim().isNotEmpty && total > 0;
    return AlertDialog(
      title: Text(tr(context, 'New handwork challan')),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _design,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                    labelText: tr(context, 'Design number'), border: const OutlineInputBorder()),
              ),
              const VGap(Gap.sm),
              TextField(
                controller: _party,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                    labelText: tr(context, 'Jobber / party name'),
                    border: const OutlineInputBorder()),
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
                            labelText: tr(context, 'Colour'),
                            border: const OutlineInputBorder(),
                            isDense: true),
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
                            labelText: tr(context, 'Pieces'),
                            border: const OutlineInputBorder(),
                            isDense: true),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ]),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => setState(() =>
                      _rows.add((TextEditingController(), TextEditingController()))),
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(tr(context, 'Add colour')),
                ),
              ),
              const VGap(Gap.xs),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _rate,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
                    decoration: InputDecoration(
                        labelText: tr(context, 'Rate (optional)'),
                        border: const OutlineInputBorder()),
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
              TextField(
                controller: _note,
                decoration: InputDecoration(
                    labelText: tr(context, 'Note (optional)'), border: const OutlineInputBorder()),
              ),
              const VGap(Gap.sm),
              Text('${tr(context, 'Total')}: $total',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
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
                    _HwDraft(
                      designNo: _design.text.trim(),
                      party: _party.text.trim(),
                      workType: _workType.text.trim(),
                      given: given,
                      rate: num.tryParse(_rate.text.trim()),
                      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
                      date: _date,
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
class _HwReceiveDialog extends StatefulWidget {
  final Map<String, int> given;
  const _HwReceiveDialog({required this.given});
  @override
  State<_HwReceiveDialog> createState() => _HwReceiveDialogState();
}

class _HwReceiveDialogState extends State<_HwReceiveDialog> {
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
                    Expanded(
                        flex: 2, child: Text('$c  (${tr(context, 'of')} ${widget.given[c] ?? 0})')),
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: _qty[c],
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration:
                            const InputDecoration(border: OutlineInputBorder(), isDense: true),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ]),
                ),
              const VGap(Gap.sm),
              Text('${tr(context, 'Total')}: $total',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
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

// ------------------------------------------------------------------------ PDF
/// Build + share a simple handwork challan PDF with the firm letterhead.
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
  final colours = w.given.keys.toList();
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
            pw.Text(_dmy(w.dateOut), style: const pw.TextStyle(fontSize: 10)),
          ]),
          pw.SizedBox(height: 6),
          if (w.designNo.isNotEmpty) pw.Text('Design: ${w.designNo}'),
          if (w.party.isNotEmpty) pw.Text('Jobber: ${w.party}'),
          if (w.workType.isNotEmpty) pw.Text('Work: ${w.workType}'),
          if (w.rate != null) pw.Text('Rate: ${_money(w.rate!)}'),
          pw.SizedBox(height: 10),
          pw.Table.fromTextArray(
            headers: ['Colour', 'Sent', if (w.isClosed) 'Received'],
            data: [
              for (final c in colours)
                [c, '${w.given[c] ?? 0}', if (w.isClosed) '${w.received[c] ?? 0}'],
              [
                'Total',
                '${w.givenTotal}',
                if (w.isClosed) '${w.receivedTotal}',
              ],
            ],
            cellStyle: const pw.TextStyle(fontSize: 10),
            headerStyle: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
          ),
          if (w.note != null && w.note!.isNotEmpty) ...[
            pw.SizedBox(height: 8),
            pw.Text('Note: ${w.note}', style: const pw.TextStyle(fontSize: 9)),
          ],
        ],
      ),
    ),
  );
  return doc.save();
}
