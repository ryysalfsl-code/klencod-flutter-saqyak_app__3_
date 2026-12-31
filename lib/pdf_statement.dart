import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'config.dart';
import 'data.dart';
import 'util.dart';

Future<Uint8List> buildStatementPdf(Statement s) async {
  final font = await PdfGoogleFonts.cairoRegular();
  final bold = await PdfGoogleFonts.cairoBold();
  final doc = pw.Document(theme: pw.ThemeData.withFont(base: font, bold: bold));
  const blue = PdfColor.fromInt(0xFF0277BD);
  const light = PdfColor.fromInt(0xFFE3F2FD);

  pw.Widget cell(String t, {int flex = 1, bool b = false, PdfColor? color}) => pw.Expanded(
        flex: flex,
        child: pw.Container(
          padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          alignment: pw.Alignment.center,
          child: pw.Text(t,
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                  fontSize: 10, fontWeight: b ? pw.FontWeight.bold : pw.FontWeight.normal, color: color)),
        ),
      );

  pw.Widget box(String label, String value) => pw.Expanded(
        child: pw.Container(
          margin: const pw.EdgeInsets.symmetric(horizontal: 3),
          padding: const pw.EdgeInsets.all(8),
          decoration: pw.BoxDecoration(color: light, borderRadius: pw.BorderRadius.circular(6)),
          child: pw.Column(children: [
            pw.Text(label, style: const pw.TextStyle(fontSize: 10)),
            pw.SizedBox(height: 3),
            pw.Text(value, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: blue)),
          ]),
        ),
      );

  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    textDirection: pw.TextDirection.rtl,
    margin: const pw.EdgeInsets.all(28),
    build: (ctx) => [
      pw.Container(
        padding: const pw.EdgeInsets.all(14),
        decoration: pw.BoxDecoration(color: blue, borderRadius: pw.BorderRadius.circular(8)),
        child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text(AppConfig.appName,
                style: pw.TextStyle(color: PdfColors.white, fontSize: 18, fontWeight: pw.FontWeight.bold)),
            pw.Text(s.title, style: const pw.TextStyle(color: PdfColors.white, fontSize: 12)),
          ]),
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
            pw.Text(s.name,
                style: pw.TextStyle(color: PdfColors.white, fontSize: 14, fontWeight: pw.FontWeight.bold)),
            pw.Text(dt(DateTime.now().toIso8601String()),
                style: const pw.TextStyle(color: PdfColors.white, fontSize: 9)),
          ]),
        ]),
      ),
      pw.SizedBox(height: 12),
      pw.Row(children: [
        box(s.incLabel, money(s.totalInc)),
        box(s.decLabel, money(s.totalDec)),
        box(s.balLabel, money(s.balance)),
      ]),
      pw.SizedBox(height: 12),
      pw.Container(
        color: blue,
        child: pw.Row(children: [
          cell('التاريخ', flex: 3, b: true, color: PdfColors.white),
          cell('البيان', flex: 6, b: true, color: PdfColors.white),
          cell(s.incLabel, flex: 3, b: true, color: PdfColors.white),
          cell(s.decLabel, flex: 3, b: true, color: PdfColors.white),
          cell('الرصيد', flex: 3, b: true, color: PdfColors.white),
        ]),
      ),
      for (var i = 0; i < s.rows.length; i++)
        pw.Container(
          color: i.isEven ? PdfColors.white : PdfColors.grey100,
          child: pw.Row(children: [
            cell(dt(s.rows[i].date.toIso8601String()), flex: 3),
            cell(s.rows[i].desc, flex: 6),
            cell(s.rows[i].inc == 0 ? '-' : money(s.rows[i].inc), flex: 3),
            cell(s.rows[i].dec == 0 ? '-' : money(s.rows[i].dec), flex: 3),
            cell(money(s.rows[i].bal), flex: 3, b: true),
          ]),
        ),
      pw.SizedBox(height: 10),
      pw.Divider(color: blue),
      pw.Text('${s.balLabel}: ${money(s.balance)} ${AppConfig.currency}',
          style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: blue)),
    ],
  ));
  return doc.save();
}

Future<void> shareStatementPdf(Statement s) async {
  final bytes = await buildStatementPdf(s);
  await Printing.sharePdf(bytes: bytes, filename: 'statement.pdf');
}

Future<void> printStatementPdf(Statement s) async {
  final bytes = await buildStatementPdf(s);
  await Printing.layoutPdf(onLayout: (_) async => bytes);
}
