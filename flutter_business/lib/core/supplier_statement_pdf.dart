import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'business_format.dart';
import 'pack_pricing.dart';

String statementDay(dynamic v) {
  final d = v is DateTime ? v : DateTime.tryParse('${v ?? ''}')?.toLocal();
  if (d == null) return '';
  return '${d.year}/${'${d.month}'.padLeft(2, '0')}/${'${d.day}'.padLeft(2, '0')}';
}

String statementPeriod(DateTime? from, DateTime? to) => from == null && to == null
    ? 'كل الفترة'
    : from == null
    ? 'لحد ${statementDay(to)}'
    : to == null
    ? 'من ${statementDay(from)}'
    : 'من ${statementDay(from)} إلى ${statementDay(to)}';

List<Map<String, dynamic>> statementRows(dynamic raw) => raw is List
    ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
    : <Map<String, dynamic>>[];

/// The supplier's statement for a period, ready to print on A4.
Future<Uint8List> buildSupplierStatementPdf(
  Map<String, dynamic> data, {
  required String supplierName,
  required DateTime? from,
  required DateTime? to,
  required pw.Font regular,
  required pw.Font bold,
}) {
  num n(dynamic v) => num.tryParse('${v ?? ''}') ?? 0;
  String money(dynamic v) => BusinessFormat.money(n(v));
  final rows = statementRows(data['rows']);
  final settlements = statementRows(data['settlements']);
  final navy = PdfColor.fromHex('#12305C');
  final soft = PdfColor.fromHex('#EEF3FA');
  final line = PdfColor.fromHex('#D5DEEA');
  final doc = pw.Document(theme: pw.ThemeData.withFont(base: regular, bold: bold));

  pw.Widget cell(String text, {bool head = false, bool strong = false}) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
    child: pw.Text(text, textAlign: pw.TextAlign.right, style: pw.TextStyle(
      fontSize: 8.5,
      color: head ? PdfColors.white : PdfColors.black,
      fontWeight: head || strong ? pw.FontWeight.bold : pw.FontWeight.normal)),
  );

  // The first column listed is drawn on the left, so columns are reversed.
  pw.Widget table(List<String> heads, List<double> widths, List<List<String>> body) {
    final count = heads.length;
    return pw.Table(
      border: pw.TableBorder.all(color: line, width: .6),
      columnWidths: {for (var i = 0; i < count; i++) i: pw.FlexColumnWidth(widths[count - 1 - i])},
      children: [
        pw.TableRow(repeat: true, decoration: pw.BoxDecoration(color: navy),
          children: [for (final h in heads.reversed) cell(h, head: true)]),
        for (final (i, r) in body.indexed)
          pw.TableRow(
            decoration: pw.BoxDecoration(color: i.isOdd ? soft : PdfColors.white),
            children: [for (var c = count - 1; c >= 0; c--) cell(r[c], strong: c == count - 1)]),
      ],
    );
  }

  pw.Widget box(String label, dynamic value, {bool main = false}) => pw.Expanded(child: pw.Container(
    margin: const pw.EdgeInsets.symmetric(horizontal: 3),
    padding: const pw.EdgeInsets.symmetric(vertical: 9, horizontal: 6),
    decoration: pw.BoxDecoration(
      color: main ? navy : soft, borderRadius: pw.BorderRadius.circular(7)),
    child: pw.Column(children: [
      pw.Text(label, style: pw.TextStyle(fontSize: 8.5, color: main ? PdfColors.white : PdfColors.grey800)),
      pw.SizedBox(height: 3),
      pw.Text(money(value), style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold,
        color: main ? PdfColors.white : navy)),
    ]),
  ));

  pw.Widget title(String text) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
    child: pw.Text(text, style: pw.TextStyle(fontSize: 11.5, fontWeight: pw.FontWeight.bold, color: navy)),
  );

  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(28),
    textDirection: pw.TextDirection.rtl,
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    maxPages: 200,
    footer: (c) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 8),
      child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        pw.Text('صفحة ${c.pageNumber} من ${c.pagesCount}',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
        pw.Text('صدر من منصة آلين بتاريخ ${statementDay(DateTime.now())}',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
      ]),
    ),
    build: (_) => [
      pw.Container(
        padding: const pw.EdgeInsets.all(14),
        decoration: pw.BoxDecoration(color: navy, borderRadius: pw.BorderRadius.circular(9)),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
          pw.Text('منصة آلين', style: pw.TextStyle(fontSize: 18, color: PdfColors.white, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 3),
          pw.Text('كشف حساب مورّد', style: const pw.TextStyle(fontSize: 10.5, color: PdfColors.white)),
        ]),
      ),
      pw.SizedBox(height: 12),
      pw.Text(supplierName, style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold)),
      pw.Text(statementPeriod(from, to), style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey800)),
      pw.SizedBox(height: 10),
      pw.Row(children: [
        // Drawn left to right: the final balance ends up on the left.
        box('الباقي للمورّد', data['closing'], main: true),
        box('استلم بالفترة', data['settled']),
        box('حقه بالفترة', data['earned']),
        box('رصيد سابق', data['opening']),
      ]),
      title('البيعات (${data['sales_count'] ?? rows.length})'),
      if (data['truncated'] == true)
        pw.Text('انطبعت أول ${rows.length} بيعة بس، والمجاميع فوق كاملة. اختار فترة أقصر حتى تطلع كلها.',
          style: pw.TextStyle(fontSize: 9, color: PdfColors.red800, fontWeight: pw.FontWeight.bold)),
      if (rows.isEmpty)
        pw.Text('ماكو بيعات بهذي الفترة', style: const pw.TextStyle(fontSize: 9.5))
      else
        table(const ['التاريخ', 'رقم الطلب', 'المادة', 'القطع', 'سعر البيع', 'حق المورّد'],
          const [1.25, 1.9, 3.1, .75, 1.35, 1.4], [
            for (final r in rows) [
              statementDay(r['created_at']), '${r['order_number'] ?? ''}', '${r['title'] ?? ''}',
              '${orderPieces(r).round()}', money(r['merchandise_total']), money(r['amount']),
            ],
          ]),
      title('المبالغ اللي استلمها (${settlements.length})'),
      if (settlements.isEmpty)
        pw.Text('ماكو تسويات بهذي الفترة', style: const pw.TextStyle(fontSize: 9.5))
      else
        table(const ['التاريخ', 'عن كم بيعة', 'ملاحظة', 'المبلغ'], const [1.3, 1.1, 3, 1.4], [
          for (final s in settlements) [
            statementDay(s['created_at']), '${s['orders_count'] ?? 0}',
            '${s['note'] ?? ''}' == 'null' ? '' : '${s['note'] ?? ''}', money(s['amount']),
          ],
        ]),
      pw.SizedBox(height: 26),
      pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceAround, children: [
        pw.Text('توقيع منصة آلين: ....................', style: const pw.TextStyle(fontSize: 9.5)),
        pw.Text('توقيع المورّد: ....................', style: const pw.TextStyle(fontSize: 9.5)),
      ]),
    ],
  ));
  return doc.save();
}
