import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Everything the PDF needs as plain text, so it can be built and tested without the app state.
class InvoiceData {
  InvoiceData({
    required this.business, required this.forMonth, required this.printDate, required this.name,
    this.meter = '', this.box = '', this.amps = '', this.rows = const [], required this.total,
    this.totalAlt = '', this.balanceLabel = '', this.balance = '', this.balanceBad = false,
    this.phones = '', this.note = '', this.logoBase64 = '', this.titleLabel = 'فاتورة', this.monthLabel = 'عن شهر',
    this.photo, this.printLabel = 'تاريخ الطباعة', this.totalLabel = 'المجموع', this.meterLabel = 'العداد', this.boxLabel = 'العلبة', this.ampsLabel = 'أمبير',
  });
  final String business, forMonth, printDate, name, meter, box, amps, total, totalAlt, balanceLabel, balance, phones, note, logoBase64;
  final String titleLabel, monthLabel, printLabel, totalLabel, meterLabel, boxLabel, ampsLabel;
  final bool balanceBad;
  final Uint8List? photo;
  final List<(String, String)> rows; // label, value
}

enum InvoiceSize { a5, roll80 }

Future<pw.ThemeData> _theme() async {
  final reg = pw.Font.ttf(await rootBundle.load('assets/fonts/Tajawal-Regular.ttf'));
  final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/Tajawal-Bold.ttf'));
  return pw.ThemeData.withFont(base: reg, bold: bold);
}

Future<Uint8List> buildInvoicePdf(InvoiceData d, InvoiceSize size, {pw.ThemeData? theme}) async {
  final doc = pw.Document(theme: theme ?? await _theme());
  final small = size == InvoiceSize.roll80;
  final ink = PdfColor.fromHex('#10222B');
  final muted = PdfColor.fromHex('#5B6B73');
  final line = PdfColor.fromHex('#D5DCDF');
  final fs = small ? 9.0 : 12.0;
  pw.Widget txt(String s, {double? size, bool bold = false, PdfColor? color, pw.TextAlign align = pw.TextAlign.right}) =>
      pw.Text(s, textDirection: pw.TextDirection.rtl, textAlign: align, style: pw.TextStyle(wordSpacing: 2.5, fontSize: size ?? fs, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal, color: color ?? ink));
  pw.Widget row(String k, String v, {bool bold = false}) => pw.Padding(
      padding: pw.EdgeInsets.symmetric(vertical: small ? 2.5 : 5),
      child: pw.Row(children: [pw.Expanded(child: txt(k, color: muted, size: fs, bold: false)), txt(v, bold: bold, size: bold ? fs + 2 : fs, align: pw.TextAlign.left)]));
  pw.MemoryImage? logo;
  if (d.logoBase64.isNotEmpty) {
    try {
      logo = pw.MemoryImage(base64Decode(d.logoBase64));
    } catch (_) {}
  }
  final body = pw.Directionality(
    textDirection: pw.TextDirection.rtl,
    child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
      pw.Container(
        color: ink,
        padding: pw.EdgeInsets.all(small ? 8 : 14),
        child: pw.Row(children: [
          if (logo != null) pw.Container(width: small ? 28 : 42, height: small ? 28 : 42, color: PdfColors.white, child: pw.Image(logo, fit: pw.BoxFit.contain)),
          if (logo != null) pw.SizedBox(width: 8),
          pw.Expanded(child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            txt(d.business, size: fs + 3, bold: true, color: PdfColors.white),
            txt(d.titleLabel, size: fs - 1, color: PdfColors.grey300),
          ])),
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
            txt('${d.monthLabel} ${d.forMonth}', bold: true, color: PdfColors.white, size: fs),
            txt('${d.printLabel} ${d.printDate}', size: fs - 2, color: PdfColors.grey300),
          ]),
        ]),
      ),
      pw.SizedBox(height: small ? 8 : 14),
      txt(d.name, size: fs + 5, bold: true),
      pw.SizedBox(height: 3),
      pw.Wrap(spacing: 12, children: [
        if (d.meter.isNotEmpty) txt('${d.meterLabel} ${d.meter}', color: muted, size: fs - 1),
        if (d.box.isNotEmpty) txt('${d.boxLabel} ${d.box}', color: muted, size: fs - 1),
        if (d.amps.isNotEmpty) txt('${d.ampsLabel} ${d.amps}', color: muted, size: fs - 1),
      ]),
      pw.SizedBox(height: small ? 6 : 10),
      pw.Container(
        decoration: pw.BoxDecoration(border: pw.Border.all(color: line, width: .8), borderRadius: pw.BorderRadius.circular(6)),
        padding: pw.EdgeInsets.symmetric(horizontal: small ? 6 : 12, vertical: small ? 4 : 8),
        child: pw.Column(children: [for (final r in d.rows) row(r.$1, r.$2)]),
      ),
      pw.SizedBox(height: small ? 6 : 10),
      pw.Container(
        padding: pw.EdgeInsets.all(small ? 7 : 12),
        decoration: pw.BoxDecoration(color: PdfColor.fromHex('#EAF4F4'), borderRadius: pw.BorderRadius.circular(6)),
        child: pw.Column(children: [
          pw.Row(children: [pw.Expanded(child: txt(d.totalLabel, bold: true, size: fs + 1)), txt(d.total, bold: true, size: fs + 5, align: pw.TextAlign.left)]),
          if (d.totalAlt.isNotEmpty) pw.Align(alignment: pw.Alignment.centerLeft, child: txt(d.totalAlt, color: muted, size: fs - 1, align: pw.TextAlign.left)),
        ]),
      ),
      if (d.balanceLabel.isNotEmpty) pw.Padding(
          padding: pw.EdgeInsets.only(top: small ? 6 : 10),
          child: pw.Row(children: [
            pw.Expanded(child: txt(d.balanceLabel, bold: true, color: d.balanceBad ? PdfColor.fromHex('#B3261E') : PdfColor.fromHex('#1B7F4B'))),
            if (d.balance.isNotEmpty) txt(d.balance, bold: true, color: PdfColor.fromHex('#B3261E'), align: pw.TextAlign.left),
          ])),
      if (d.photo != null) pw.Padding(
          padding: pw.EdgeInsets.fromLTRB(small ? 8 : 14, 6, small ? 8 : 14, 0),
          child: pw.Center(child: pw.Container(height: small ? 70 : 110, child: pw.Image(pw.MemoryImage(d.photo!), fit: pw.BoxFit.contain)))),
      if (d.phones.isNotEmpty || d.note.isNotEmpty) pw.Padding(
          padding: pw.EdgeInsets.only(top: small ? 10 : 18),
          child: pw.Container(
              padding: pw.EdgeInsets.only(top: small ? 6 : 10),
              decoration: pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: line, width: .8))),
              child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
                if (d.phones.isNotEmpty) txt(d.phones, bold: true, size: fs - 1, align: pw.TextAlign.center),
                if (d.note.isNotEmpty) pw.Padding(padding: const pw.EdgeInsets.only(top: 3), child: txt(d.note, color: muted, size: fs - 1.5, align: pw.TextAlign.center)),
              ]))),
    ]),
  );
  if (small) {
    doc.addPage(pw.Page(pageFormat: const PdfPageFormat(80 * PdfPageFormat.mm, double.infinity, marginAll: 4 * PdfPageFormat.mm), build: (_) => body));
  } else {
    doc.addPage(pw.Page(pageFormat: PdfPageFormat.a5.copyWith(marginLeft: 28, marginRight: 28, marginTop: 28, marginBottom: 28), build: (_) => body));
  }
  return doc.save();
}
