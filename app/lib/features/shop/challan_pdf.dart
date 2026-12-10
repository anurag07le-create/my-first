import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/core/i18n.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import '../../core/format.dart';
import '../../models/shop.dart';
import '../../providers/providers.dart';
import '../common/widgets.dart';

/// Build + share a jobwork challan PDF for [ch].
Future<void> sharePdf(BuildContext context, WidgetRef ref, RawChallan ch) async {
  try {
    final settings = await ref.read(shopRepo).settings();
    final lots = ref.read(shopLotsProvider).valueOrNull ?? const [];
    final lotById = {for (final l in lots) l.id: l};
    // source inward (party / bill / fabric) from the first line's lot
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
    final bytes = await _build(ch, settings, src, fabric);
    final dir = Directory.systemTemp;
    final safe = (ch.challanNo ?? ch.id).replaceAll(RegExp(r'[^\w-]'), '');
    final file = File('${dir.path}/Challan-$safe.pdf');
    await file.writeAsBytes(bytes);
    await Share.shareXFiles([XFile(file.path)], subject: 'Challan ${ch.challanNo ?? ''}');
  } catch (e) {
    if (context.mounted) showSnack(context, '${tr(context, 'Could not create the PDF')}: $e', error: true);
  }
}

Future<Uint8List> _build(RawChallan ch, ShopSettings s, RawInward? src, String fabric) async {
  final doc = pw.Document();
  final firm = s.firm.isEmpty ? 'TM TEXTILES' : s.firm;
  final terms = s.terms;
  final sizes = ['M', 'L', 'XL', 'XXL'];
  final totSizes = [0, 0, 0, 0];
  num used = 0, left = 0;
  int pcs = 0;
  for (final l in ch.lines) {
    for (var i = 0; i < 4; i++) {
      totSizes[i] += l.sizes[i];
    }
    used += l.metresUsed;
    left += l.leftM;
    pcs += l.pieces;
  }

  pw.Widget kv(String k, String v) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 1),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.SizedBox(width: 78, child: pw.Text(k, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9))),
          pw.Expanded(child: pw.Text(v, style: const pw.TextStyle(fontSize: 9))),
        ]),
      );

  pw.Widget cell(String t, {bool head = false}) => pw.Container(
        alignment: pw.Alignment.center,
        padding: const pw.EdgeInsets.all(3),
        decoration: pw.BoxDecoration(border: pw.Border.all(width: 1)),
        child: pw.Text(t, style: pw.TextStyle(fontSize: 9, fontWeight: head ? pw.FontWeight.bold : pw.FontWeight.normal)),
      );

  // per-colour size table: columns = colours
  final cols = ch.lines;
  final sizeTable = pw.Table(children: [
    pw.TableRow(children: [cell('SIZE', head: true), ...cols.map((l) => cell((l.colour.isEmpty ? '-' : l.colour).toUpperCase(), head: true))]),
    for (var i = 0; i < 4; i++)
      pw.TableRow(children: [cell(sizes[i], head: true), ...cols.map((l) => cell('${l.sizes[i]}'))]),
    pw.TableRow(children: [cell('PCS', head: true), ...cols.map((l) => cell('${l.pieces}'))]),
  ]);

  doc.addPage(pw.Page(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(24),
    build: (ctx) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
      pw.Center(child: pw.Text(firm, style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold))),
      if (s.address.isNotEmpty)
        pw.Container(
          alignment: pw.Alignment.center,
          padding: const pw.EdgeInsets.all(5),
          margin: const pw.EdgeInsets.symmetric(vertical: 4),
          decoration: pw.BoxDecoration(border: pw.Border.all(width: 1)),
          child: pw.Text(s.address, style: const pw.TextStyle(fontSize: 9), textAlign: pw.TextAlign.center),
        ),
      pw.Container(
        alignment: pw.Alignment.center,
        padding: const pw.EdgeInsets.all(3),
        margin: const pw.EdgeInsets.only(bottom: 6),
        decoration: pw.BoxDecoration(border: pw.Border.all(width: 1)),
        child: pw.Text('JOBWORK', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
      ),
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Expanded(
          child: pw.Container(
            padding: const pw.EdgeInsets.all(6),
            decoration: pw.BoxDecoration(border: pw.Border.all(width: 1)),
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              kv('NAME', ch.isFactory ? 'Factory' : (ch.jobber?.name ?? '')),
              if (ch.jobber?.gst?.isNotEmpty == true) kv('GST NO.', ch.jobber!.gst!),
              if (ch.jobber?.mobile?.isNotEmpty == true) kv('MOBILE', ch.jobber!.mobile!),
              kv('RETURN DATE', dateOnly(ch.returnDate)),
            ]),
          ),
        ),
        pw.SizedBox(width: 6),
        pw.Expanded(
          child: pw.Container(
            padding: const pw.EdgeInsets.all(6),
            decoration: pw.BoxDecoration(border: pw.Border.all(width: 1)),
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              kv('CH NO', ch.challanNo ?? '–'),
              kv('DATE', dateOnly(ch.chDate)),
              kv('PARTY', src?.party ?? ''),
              kv('PARTY BILL', src?.partyBillNo ?? ''),
              kv('FABRIC', fabric),
              kv('D.NO.', ch.designNo ?? ''),
              kv('JOB TYPE', ch.isFactory ? 'Factory' : 'Outside Job'),
              kv('CUTTING', ch.cuttingType ?? ''),
            ]),
          ),
        ),
      ]),
      pw.SizedBox(height: 6),
      pw.Table(children: [
        pw.TableRow(children: [
          cell('TOP CUT', head: true),
          cell(ch.topCut == null ? '-' : '${ch.topCut} MTR'),
          cell('BOTTOM CUT', head: true),
          cell(ch.bottomCut == null ? '-' : '${ch.bottomCut} MTR'),
        ]),
        pw.TableRow(children: [
          cell('ASTAR', head: true),
          cell(ch.astar?.isNotEmpty == true ? ch.astar! : '-'),
          cell('LENGTH', head: true),
          cell(ch.lengthInch?.isNotEmpty == true ? '${ch.lengthInch} INCH' : '-'),
        ]),
      ]),
      pw.SizedBox(height: 6),
      sizeTable,
      pw.SizedBox(height: 6),
      pw.Table(children: [
        pw.TableRow(children: [cell('TOTAL PCS', head: true), cell('$pcs')]),
        pw.TableRow(children: [cell('FABRIC USED', head: true), cell('${metres(used)} m')]),
        pw.TableRow(children: [cell('FABRIC TO RETURN', head: true), cell('${metres(left)} m')]),
      ]),
      if (terms.isNotEmpty) ...[
        pw.SizedBox(height: 8),
        pw.Text('RULES:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10, decoration: pw.TextDecoration.underline)),
        pw.Text(terms, style: const pw.TextStyle(fontSize: 9)),
      ],
    ]),
  ));
  return doc.save();
}
