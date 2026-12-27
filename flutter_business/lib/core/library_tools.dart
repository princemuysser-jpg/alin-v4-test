import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'business_format.dart';
import 'library_flow.dart';

/// One line of the print list: a title and how many copies to print.
class PrintLine {
  final String title;
  final int copies;
  final int orders;

  const PrintLine(this.title, this.copies, this.orders);
}

/// What the library did today.
class LibraryDay {
  final int delivered;
  final num cash;
  final num profit;

  const LibraryDay(this.delivered, this.cash, this.profit);
}

/// Helpers for the library dashboard: search, print list, the student's
/// pickup code, waiting time and today's money.
class LibraryTools {
  static String _t(dynamic v) {
    final t = '${v ?? ''}'.trim();
    return t == 'null' ? '' : t;
  }

  static num _n(dynamic v) => num.tryParse('${v ?? ''}') ?? 0;

  /// Arabic and Persian digits become Latin, everything else but digits goes.
  static String digits(String value) {
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    const persian = '۰۱۲۳۴۵۶۷۸۹';
    final out = StringBuffer();
    for (final ch in value.split('')) {
      final a = arabic.indexOf(ch);
      final p = persian.indexOf(ch);
      if (a >= 0) {
        out.write(a);
      } else if (p >= 0) {
        out.write(p);
      } else if (RegExp(r'[0-9]').hasMatch(ch)) {
        out.write(ch);
      }
    }
    return out.toString();
  }

  /// Name, phone, order number or title contains the query.
  static bool matches(Map<String, dynamic> order, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    final qDigits = digits(q);
    final text = [
      order['student_name'],
      order['order_number'],
      order['id'],
      order['title'],
    ].map((v) => _t(v).toLowerCase()).join(' ');
    if (text.contains(q)) return true;
    if (qDigits.length >= 3) {
      if (digits(_t(order['student_phone'])).contains(qDigits)) return true;
      if (digits(_t(order['order_number'])).contains(qDigits)) return true;
    }
    return false;
  }

  /// Orders still to be printed or prepared, grouped by title, most copies first.
  static List<PrintLine> printList(List<Map<String, dynamic>> orders) {
    final copies = <String, int>{};
    final count = <String, int>{};
    for (final o in orders) {
      final stage = LibraryFlow.stage(o);
      if (stage != 0 && stage != 1) continue;
      final title = _t(o['title']).isEmpty ? 'بدون عنوان' : _t(o['title']);
      final qty = _n(o['qty']).toInt();
      copies[title] = (copies[title] ?? 0) + (qty <= 0 ? 1 : qty);
      count[title] = (count[title] ?? 0) + 1;
    }
    final lines = [
      for (final e in copies.entries) PrintLine(e.key, e.value, count[e.key]!),
    ]..sort((a, b) {
        final byCopies = b.copies.compareTo(a.copies);
        return byCopies != 0 ? byCopies : a.title.compareTo(b.title);
      });
    return lines;
  }

  /// Last four digits of the student's phone, the code they say at pickup.
  static String pickupCode(Map<String, dynamic> order) {
    final d = digits(_t(order['student_phone']));
    return d.length < 4 ? '' : d.substring(d.length - 4);
  }

  /// Whole days a ready pickup order has waited, or null when not waiting.
  static int? waitingDays(Map<String, dynamic> order, DateTime now) {
    if ('${order['status']}' != 'ready' || LibraryFlow.isDelivery(order)) {
      return null;
    }
    final raw = order['ready_at'] ?? order['updated_at'];
    final at = DateTime.tryParse(_t(raw))?.toLocal();
    if (at == null) return null;
    return now.difference(at).inHours ~/ 24;
  }

  /// Iraqi numbers to the international form WhatsApp expects.
  static String? whatsAppNumber(String phone) {
    var d = digits(phone);
    if (d.isEmpty) return null;
    if (d.startsWith('00')) d = d.substring(2);
    if (d.startsWith('0') && d.length == 11) d = '964${d.substring(1)}';
    if (d.length == 10 && d.startsWith('7')) d = '964$d';
    return d.length >= 11 ? d : null;
  }

  static Uri? readyMessage(Map<String, dynamic> order, String placeName) {
    final number = whatsAppNumber(_t(order['student_phone']));
    if (number == null) return null;
    final name = _t(order['student_name']);
    final title = _t(order['title']);
    final total = _n(order['total']);
    final paid = '${order['payment_status']}' == 'paid';
    final text = [
      'هلا${name.isEmpty ? '' : ' $name'} 🌷',
      'طلبك${title.isEmpty ? '' : ' ($title)'} جاهز ب$placeName من منصة آلين.',
      if (!paid && total > 0) 'المبلغ: ${BusinessFormat.money(total)}',
      'تكدر تجي تستلمه، وكول آخر أربع أرقام من رقم تلفونك.',
    ].join('\n');
    return Uri.https('wa.me', '/$number', {'text': text});
  }

  /// Orders handed over today, the cash taken from students and the share earned.
  static LibraryDay today(List<Map<String, dynamic>> orders, DateTime now) {
    var delivered = 0;
    num cash = 0;
    num profit = 0;
    for (final o in orders) {
      if (!LibraryFlow.doneStatuses.contains('${o['status']}')) continue;
      final at = DateTime.tryParse(
        _t(o['delivered_at'] ?? o['completed_at'] ?? o['updated_at']),
      )?.toLocal();
      if (at == null ||
          at.year != now.year ||
          at.month != now.month ||
          at.day != now.day) {
        continue;
      }
      delivered++;
      profit += _n(o['library_profit']);
      if (!LibraryFlow.isDelivery(o) && '${o['payment_status']}' != 'paid') {
        cash += _n(o['total']);
      }
    }
    return LibraryDay(delivered, cash, profit);
  }

  static Future<Uint8List> buildPrintListPdf(
    List<PrintLine> lines, {
    required String place,
    required DateTime date,
    pw.Font? regularFont,
    pw.Font? boldFont,
  }) async {
    final regular = regularFont ?? await PdfGoogleFonts.cairoRegular();
    final bold = boldFont ?? await PdfGoogleFonts.cairoBold();
    final doc = pw.Document(theme: pw.ThemeData.withFont(base: regular, bold: bold));
    final total = lines.fold<int>(0, (s, l) => s + l.copies);
    final ink = PdfColor.fromHex('#14213D');
    final line = PdfColor.fromHex('#C9D3E3');
    final head = PdfColor.fromHex('#FFF3DC');
    pw.Widget cell(String text, {bool strong = false, pw.TextAlign align = pw.TextAlign.right}) =>
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          child: pw.Text(text, textAlign: align,
            style: pw.TextStyle(font: strong ? bold : regular, fontSize: 12, color: ink)),
        );
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      textDirection: pw.TextDirection.rtl,
      margin: const pw.EdgeInsets.all(28),
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      build: (_) => [
        pw.Text('قائمة الطباعة — $place',
          style: pw.TextStyle(font: bold, fontSize: 20, color: ink)),
        pw.SizedBox(height: 4),
        pw.Text('${date.year}/${date.month}/${date.day} • ${lines.length} عنوان • $total نسخة',
          style: pw.TextStyle(font: regular, fontSize: 11, color: PdfColor.fromHex('#5F6B7A'))),
        pw.SizedBox(height: 14),
        pw.Table(
          border: pw.TableBorder.all(color: line, width: .8),
          columnWidths: const {
            0: pw.FlexColumnWidth(6),
            1: pw.FlexColumnWidth(2),
            2: pw.FlexColumnWidth(2),
            3: pw.FlexColumnWidth(1.4),
          },
          children: [
            pw.TableRow(
              decoration: pw.BoxDecoration(color: head),
              children: [
                cell('المادة', strong: true),
                cell('النسخ', strong: true, align: pw.TextAlign.center),
                cell('الطلبات', strong: true, align: pw.TextAlign.center),
                cell('تم', strong: true, align: pw.TextAlign.center),
              ],
            ),
            for (final l in lines)
              pw.TableRow(children: [
                cell(l.title),
                cell('${l.copies}', strong: true, align: pw.TextAlign.center),
                cell('${l.orders}', align: pw.TextAlign.center),
                cell(''),
              ]),
          ],
        ),
      ],
    ));
    return doc.save();
  }

  static Future<void> printPrintList(List<PrintLine> lines, String place) =>
      Printing.layoutPdf(
        name: 'قائمة الطباعة',
        format: PdfPageFormat.a4,
        onLayout: (_) => buildPrintListPdf(lines, place: place, date: DateTime.now()),
      );
}
