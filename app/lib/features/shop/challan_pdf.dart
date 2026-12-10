import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/core/i18n.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import '../../models/shop.dart';
import '../../providers/providers.dart';
import '../common/widgets.dart';

String _dmy(DateTime? d) => d == null
    ? ''
    : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
String _n2(num n) => ((n * 100).round() / 100).toStringAsFixed(2);
String _m(num n) {
  final r = (n * 100).round() / 100;
  return r == r.roundToDouble() ? r.toStringAsFixed(0) : r.toStringAsFixed(2);
}

/// Build + share a jobwork challan PDF for [ch] in the TM Textiles paper format.
Future<void> sharePdf(BuildContext context, WidgetRef ref, RawChallan ch) async {
  try {
    final settings = await ref.read(shopRepo).settings();
    final lots = ref.read(shopLotsProvider).valueOrNull ?? await ref.read(shopRepo).lots();
    final lotById = {for (final l in lots) l.id: l};
    // Hindi rules are rendered with Flutter's text engine (correct shaping) and
    // embedded as an image — the PDF's built-in fonts can't shape Devanagari.
    final rulesImg = await _rulesImage(settings.terms);
    final bytes = await _build(ch, settings, lotById, rulesImg);
    final dir = Directory.systemTemp;
    final safe = (ch.challanNo ?? ch.id).replaceAll(RegExp(r'[^\w-]'), '');
    final file = File('${dir.path}/Challan-$safe.pdf');
    await file.writeAsBytes(bytes);
    await Share.shareXFiles([XFile(file.path)], subject: 'Challan ${ch.challanNo ?? ''}');
  } catch (e) {
    if (context.mounted) showSnack(context, '${tr(context, 'Could not create the PDF')}: $e', error: true);
  }
}

/// Render the rules text to a PNG using Flutter (shapes Hindi correctly).
Future<Uint8List?> _rulesImage(String terms) async {
  if (terms.trim().isEmpty) return null;
  const w = 1180.0;
  const pad = 8.0;
  final tp = TextPainter(
    text: TextSpan(
      text: terms,
      style: const TextStyle(color: Color(0xFF000000), fontSize: 26, height: 1.55),
    ),
    textDirection: TextDirection.ltr,
    maxLines: null,
  )..layout(maxWidth: w - pad * 2);
  final h = tp.height + pad * 2;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFFFFFFFF));
  tp.paint(canvas, const Offset(pad, pad));
  final img = await recorder.endRecording().toImage(w.toInt(), h.ceil());
  final bd = await img.toByteData(format: ui.ImageByteFormat.png);
  return bd?.buffer.asUint8List();
}

Future<Uint8List> _build(
    RawChallan ch, ShopSettings s, Map<String, RawLot> lotById, Uint8List? rulesImg) async {
  final doc = pw.Document(); // built-in Helvetica — reliable for Latin + digits
  final firm = s.firm.isEmpty ? 'TM TEXTILES' : s.firm;

  RawInward? src;
  String fabric = '';
  for (final l in ch.lines) {
    final lot = l.rawLotId == null ? null : lotById[l.rawLotId!];
    if (lot?.inward != null) {
      src = lot!.inward;
      fabric = lot.fabric?.name ?? '';
      break;
    }
  }

  final tops = ch.lines.where((l) => l.cat == 'top').toList();
  final bottoms = ch.lines.where((l) => l.cat == 'bottom').toList();
  final totalPcs = ch.lines.fold(0, (a, l) => a + l.pieces);

  pw.Widget cell(String t, {bool head = false, PdfColor? bg, double fs = 8.5, pw.TextAlign align = pw.TextAlign.center}) =>
      pw.Container(
        alignment: align == pw.TextAlign.center ? pw.Alignment.center : pw.Alignment.centerLeft,
        padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 2),
        decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.8), color: bg),
        child: pw.Text(t, textAlign: align, style: pw.TextStyle(fontSize: fs, fontWeight: head ? pw.FontWeight.bold : pw.FontWeight.normal)),
      );

  pw.Widget kv(String k, String v) => pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        pw.Expanded(flex: 4, child: cell(k, head: true, align: pw.TextAlign.left)),
        pw.Expanded(flex: 6, child: cell(v, align: pw.TextAlign.left)),
      ]);

  pw.Widget detailsTable(String title, List<RawChallanLine> lines) {
    if (lines.isEmpty) return pw.SizedBox();
    final cols = lines.map((l) {
      final lot = l.rawLotId == null ? null : lotById[l.rawLotId!];
      return (colour: l.colour.isEmpty ? '-' : l.colour, rolls: lot?.rolls ?? const <num>[]);
    }).toList();
    final maxRows = cols.fold<int>(1, (a, c) => c.rolls.length > a ? c.rolls.length : a);
    num grand = 0;
    for (final c in cols) {
      grand += c.rolls.fold<num>(0, (a, b) => a + b);
    }
    return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      pw.Container(
        width: double.infinity,
        color: PdfColors.grey300,
        padding: const pw.EdgeInsets.all(3),
        child: pw.Text(title, textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
      ),
      pw.Table(children: [
        pw.TableRow(children: [for (final c in cols) cell(c.colour.toUpperCase(), head: true), cell('TOTAL', head: true)]),
        for (var i = 0; i < maxRows; i++)
          pw.TableRow(children: [
            for (final c in cols) cell(i < c.rolls.length ? _n2(c.rolls[i]) : ''),
            i == 0 ? cell(_m(grand), head: true) : cell(''),
          ]),
        pw.TableRow(children: [
          for (final c in cols) cell(_m(c.rolls.fold<num>(0, (a, b) => a + b)), head: true),
          cell(''),
        ]),
      ]),
    ]);
  }

  pw.Widget sizeTable() {
    if (ch.lines.isEmpty) return pw.SizedBox();
    final labels = ch.lines.map((l) => '${l.colour.isEmpty ? '-' : l.colour}-${l.cat == 'top' ? 'TOP' : 'BOTT'}'.toUpperCase()).toList();
    return pw.Table(children: [
      pw.TableRow(children: [cell('SIZE', head: true, bg: PdfColors.grey300), for (final lb in labels) cell(lb, head: true, bg: PdfColors.grey300)]),
      for (var i = 0; i < 4; i++)
        pw.TableRow(children: [cell(['M', 'L', 'XL', 'XXL'][i], head: true), for (final l in ch.lines) cell('${l.sizes[i]}')]),
      pw.TableRow(children: [cell('TOTAL', head: true), for (final l in ch.lines) cell('${l.pieces}', head: true)]),
    ]);
  }

  doc.addPage(pw.Page(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(22),
    build: (ctx) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
      pw.Center(child: pw.Text(firm, style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold))),
      if (s.address.isNotEmpty)
        pw.Center(child: pw.Text(s.address, textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 8.5))),
      if (s.firmGst.isNotEmpty || s.firmMobile.isNotEmpty)
        pw.Center(
          child: pw.Text(
            [if (s.firmGst.isNotEmpty) 'GST NO. ${s.firmGst}', if (s.firmMobile.isNotEmpty) 'M. ${s.firmMobile}'].join('    '),
            style: const pw.TextStyle(fontSize: 8.5),
          ),
        ),
      pw.SizedBox(height: 4),
      pw.Container(
        alignment: pw.Alignment.center,
        padding: const pw.EdgeInsets.all(3),
        decoration: pw.BoxDecoration(border: pw.Border.all(width: 1)),
        child: pw.Text('JOBWORK', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
      ),
      pw.SizedBox(height: 4),
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Expanded(
          child: pw.Column(children: [
            kv('NAME', ch.isFactory ? 'FACTORY' : (ch.jobber?.name ?? '')),
            kv('GST NO.', ch.jobber?.gst ?? ''),
            kv('M.NO.', ch.jobber?.mobile ?? ''),
            kv('DELIVERY DATE', _dmy(ch.returnDate)),
          ]),
        ),
        pw.SizedBox(width: 6),
        pw.Expanded(
          child: pw.Column(children: [
            kv('CH NO', ch.challanNo ?? ''),
            kv('DATE', _dmy(ch.chDate)),
            kv('PARTY NAME', src?.party ?? ''),
            kv('PARTY CH.NO.', src?.partyChallanNo ?? ''),
            kv('PARTY B NO', src?.partyBillNo ?? ''),
            kv('BILL DATE', _dmy(src?.billDate)),
            kv('FABRIC', fabric),
            kv('D.NO.', ch.designNo ?? ''),
          ]),
        ),
      ]),
      pw.Container(
        width: double.infinity,
        decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.8)),
        padding: const pw.EdgeInsets.all(3),
        child: pw.Text(ch.cuttingType?.isNotEmpty == true ? ch.cuttingType!.toUpperCase() : 'SHOP CUTTING',
            textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
      ),
      pw.SizedBox(height: 6),
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Expanded(child: detailsTable('TOP DETAILS', tops)),
        if (tops.isNotEmpty && bottoms.isNotEmpty) pw.SizedBox(width: 6),
        pw.Expanded(child: detailsTable('BOTTOM DETAILS', bottoms)),
      ]),
      pw.SizedBox(height: 6),
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Expanded(
          flex: 4,
          child: pw.Table(children: [
            pw.TableRow(children: [cell('TOP CUT', head: true), cell(ch.topCut == null ? '-' : '${_n2(ch.topCut!)} MTR')]),
            pw.TableRow(children: [cell('BOTTOM CUT', head: true), cell(ch.bottomCut == null ? '-' : '${_n2(ch.bottomCut!)} MTR')]),
            pw.TableRow(children: [cell('ASTAR', head: true), cell(ch.astar?.isNotEmpty == true ? ch.astar! : '-')]),
            pw.TableRow(children: [cell('LENGTH', head: true), cell(ch.lengthInch?.isNotEmpty == true ? '${ch.lengthInch} INCH' : '-')]),
            pw.TableRow(children: [cell('TOTAL PCS', head: true), cell('$totalPcs', head: true)]),
          ]),
        ),
        pw.SizedBox(width: 6),
        pw.Expanded(flex: 7, child: sizeTable()),
      ]),
      pw.SizedBox(height: 10),
      if (rulesImg != null) ...[
        pw.Text('RULES :', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, decoration: pw.TextDecoration.underline)),
        pw.SizedBox(height: 3),
        pw.Image(pw.MemoryImage(rulesImg), fit: pw.BoxFit.fitWidth),
      ],
    ]),
  ));
  return doc.save();
}
