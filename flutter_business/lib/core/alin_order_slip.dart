import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'business_format.dart';

/// One line on the order slip.
class AlinSlipItem {
  final String name;
  final String note;
  final num qty;
  final num unit;
  final num lineTotal;
  const AlinSlipItem({
    required this.name,
    this.note = '',
    required this.qty,
    required this.unit,
    required this.lineTotal,
  });
}

/// Everything printed on the order slip, for booklets, books, products and
/// gifts alike (one order may mix them).
class AlinOrderSlip {
  final String orderNumber;
  final DateTime? date;
  final String studentName;
  final String studentPhone;
  final String area;
  final String landmark;
  final String mapUrl;
  final num locationAccuracy;
  final List<AlinSlipItem> items;
  final num subtotal;
  final num discount;
  final num delivery;
  final num total;
  final String paymentLabel;
  final bool paid;
  final String courierName;
  final String note;

  const AlinOrderSlip({
    required this.orderNumber,
    required this.date,
    required this.studentName,
    required this.studentPhone,
    required this.area,
    required this.landmark,
    required this.mapUrl,
    required this.locationAccuracy,
    required this.items,
    required this.subtotal,
    required this.discount,
    required this.delivery,
    required this.total,
    required this.paymentLabel,
    required this.paid,
    required this.courierName,
    required this.note,
  });

  static num _n(Object? v) => v is num ? v : num.tryParse('${v ?? ''}') ?? 0;
  static String _t(Object? v) {
    final s = '${v ?? ''}'.trim();
    return s == 'null' ? '' : s;
  }

  static String _first(Map<String, dynamic> row, List<String> keys) {
    for (final k in keys) {
      final v = _t(row[k]);
      if (v.isNotEmpty) return v;
    }
    return '';
  }

  static String paymentText(Object? method, Object? status) {
    final paid = '${status ?? ''}'.toLowerCase() == 'paid';
    final label = switch ('${method ?? ''}'.toLowerCase()) {
      'zaincash' => 'زين كاش',
      'qi' || 'qi_card' => 'كي كارد',
      'fib' => 'مصرف العراق الأول',
      'transfer' || 'bank_transfer' => 'تحويل',
      _ => '',
    };
    if (paid) return label.isEmpty ? 'مدفوع مسبقاً' : 'مدفوع مسبقاً ($label)';
    return 'نقداً عند الاستلام';
  }

  /// Builds the slip from a dashboard order row (grouped orders keep their
  /// rows in `_items`).
  factory AlinOrderSlip.fromOrder(Map<String, dynamic> order, {String? courierName}) {
    final rows = (order['_items'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ??
        [order];
    num rowDelivery(Map<String, dynamic> r) => _n(r['delivery_fee'] ?? r['shipping_fee']);
    num rowDiscount(Map<String, dynamic> r) => _n(r['discount'] ?? r['discount_amount']);
    num rowTotal(Map<String, dynamic> r) => _n(r['total'] ?? r['total_amount'] ?? r['amount']);
    num rowQty(Map<String, dynamic> r) {
      final q = _n(r['qty'] ?? r['quantity']);
      return q <= 0 ? 1 : q;
    }

    num rowSubtotal(Map<String, dynamic> r) {
      final explicit = _n(r['subtotal'] ?? r['items_total']);
      if (explicit > 0) return explicit;
      final v = rowTotal(r) + rowDiscount(r) - rowDelivery(r);
      return v < 0 ? 0 : v;
    }

    final items = <AlinSlipItem>[
      for (final r in rows)
        () {
          final qty = rowQty(r);
          final sub = rowSubtotal(r);
          final unit = _n(r['unit_price'] ?? r['price']);
          final kind = _t(r['kind']).toLowerCase();
          final teacher = _first(r, const ['teacher_name', 'teacher']);
          final variant = _first(r, const ['variant_label', 'model_name', 'variant_name', 'color', 'size']);
          return AlinSlipItem(
            name: _first(r, const ['title', 'item_name', 'product_name', 'name']).isEmpty
                ? 'مادة'
                : _first(r, const ['title', 'item_name', 'product_name', 'name']),
            note: kind == 'booklet' && teacher.isNotEmpty ? teacher : variant,
            qty: qty,
            unit: unit > 0 ? unit : sub / qty,
            lineTotal: sub,
          );
        }(),
    ];

    final delivery = _n(order['_delivery_fee']) > 0
        ? _n(order['_delivery_fee'])
        : rows.fold<num>(0, (s, r) => s + rowDelivery(r));
    final discount = _n(order['_discount']) > 0
        ? _n(order['_discount'])
        : rows.fold<num>(0, (s, r) => s + rowDiscount(r));
    final subtotal = items.fold<num>(0, (s, i) => s + i.lineTotal);
    final grouped = _n(order['_group_total']);
    final total = grouped > 0 ? grouped : rows.fold<num>(0, (s, r) => s + rowTotal(r));

    final lat = _n(order['delivery_latitude']);
    final lng = _n(order['delivery_longitude']);
    var mapUrl = _t(order['delivery_location_url']);
    if (mapUrl.isEmpty && lat != 0 && lng != 0) {
      mapUrl = 'https://www.google.com/maps?q=${lat.toStringAsFixed(7)},${lng.toStringAsFixed(7)}';
    }

    return AlinOrderSlip(
      orderNumber: _first(order, const ['order_number', 'receipt_number', 'id']),
      date: DateTime.tryParse(_first(order, const ['created_at', 'updated_at']))?.toLocal(),
      studentName: _first(order, const ['student_name', 'customer_name']),
      studentPhone: _first(order, const ['student_phone', 'customer_phone']),
      area: _first(order, const ['delivery_area']),
      landmark: _first(order, const ['delivery_landmark']),
      mapUrl: mapUrl,
      locationAccuracy: _n(order['delivery_location_accuracy']),
      items: items,
      subtotal: subtotal,
      discount: discount,
      delivery: delivery,
      total: total,
      paymentLabel: paymentText(order['payment_method'], order['payment_status']),
      paid: '${order['payment_status'] ?? ''}'.toLowerCase() == 'paid',
      courierName: _t(courierName),
      note: _first(order, const ['notes']),
    );
  }

  /// What the courier collects from the student.
  num get toCollect => paid ? 0 : total;

  static const _days = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
  static const _months = [
    'كانون الثاني', 'شباط', 'آذار', 'نيسان', 'أيار', 'حزيران', 'تموز', 'آب',
    'أيلول', 'تشرين الأول', 'تشرين الثاني', 'كانون الأول',
  ];

  String get dateText {
    final d = date;
    if (d == null) return '';
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final m = d.minute.toString().padLeft(2, '0');
    return '${_days[d.weekday - 1]} ${d.day} ${_months[d.month - 1]} • $h:$m ${d.hour < 12 ? 'ص' : 'م'}';
  }
}

/// Paper sizes offered before printing.
enum AlinSlipPaper { roll80, a5 }

class _Palette {
  static final blue = PdfColor.fromHex('#00369A');
  static final cyan = PdfColor.fromHex('#01B4CB');
  static final orange = PdfColor.fromHex('#F8AB2B');
  static final softBlue = PdfColor.fromHex('#EAF1FB');
  static final softCyan = PdfColor.fromHex('#E3F7FA');
  static final ink = PdfColor.fromHex('#14213D');
  static final muted = PdfColor.fromHex('#5F6B7A');
  static final line = PdfColor.fromHex('#C9D3E3');
}

/// The printable slip: brand header, order number, map code, student,
/// items, totals, and a courier stub under a cut line.
Future<Uint8List> buildAlinOrderSlipPdf(
  AlinOrderSlip s, {
  AlinSlipPaper paper = AlinSlipPaper.roll80,
  pw.Font? regularFont,
  pw.Font? boldFont,
}) async {
  final regular = regularFont ?? await PdfGoogleFonts.cairoRegular();
  final bold = boldFont ?? await PdfGoogleFonts.cairoBold();
  final doc = pw.Document(theme: pw.ThemeData.withFont(base: regular, bold: bold));
  final roll = paper == AlinSlipPaper.roll80;
  final scale = roll ? 1.0 : 1.25;
  double f(double size) => size * scale;
  String money(num v) => BusinessFormat.money(v);

  pw.TextStyle st(double size, {bool strong = false, PdfColor? color}) =>
      pw.TextStyle(font: strong ? bold : regular, fontSize: f(size), color: color ?? _Palette.ink);

  pw.Widget dashed() => pw.Padding(
    padding: pw.EdgeInsets.symmetric(vertical: f(5)),
    child: pw.Container(
      height: 0,
      decoration: pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _Palette.line, width: 0.8, style: pw.BorderStyle.dashed)),
      ),
    ),
  );

  pw.Widget row(String label, String value, {bool strong = false, PdfColor? color}) => pw.Padding(
    padding: pw.EdgeInsets.symmetric(vertical: f(1.2)),
    child: pw.Row(children: [
      pw.Expanded(child: pw.Text(label, style: st(8.5, color: _Palette.muted))),
      pw.Text(value, style: st(strong ? 9.5 : 8.5, strong: strong, color: color)),
    ]),
  );

  pw.Widget field(String label, String value) => value.isEmpty
      ? pw.SizedBox()
      : pw.Padding(
          padding: pw.EdgeInsets.symmetric(vertical: f(1)),
          child: pw.RichText(
            text: pw.TextSpan(children: [
              pw.TextSpan(text: '$label: ', style: st(8.5, color: _Palette.muted)),
              pw.TextSpan(text: value, style: st(9, strong: true)),
            ]),
          ),
        );

  final accuracy = s.locationAccuracy;
  final locationLine = s.mapUrl.isEmpty
      ? ''
      : accuracy > 0 && accuracy <= 150
          ? 'الموقع محدد ±${accuracy.round()} م'
          : accuracy > 150
              ? 'الموقع تقريبي — اعتمد على النقطة الدالة'
              : 'الموقع محدد';

  final body = pw.Directionality(
    textDirection: pw.TextDirection.rtl,
    child: pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        // brand header
        pw.Container(
          padding: pw.EdgeInsets.symmetric(vertical: f(7), horizontal: f(8)),
          decoration: pw.BoxDecoration(color: _Palette.blue, borderRadius: pw.BorderRadius.circular(f(7))),
          child: pw.Column(children: [
            pw.Text('منصة آلين', style: st(15, strong: true, color: PdfColors.white)),
            pw.Text('ملازم • قرطاسية • هدايا', style: st(7.5, color: PdfColors.white)),
          ]),
        ),
        pw.Container(height: f(3), margin: pw.EdgeInsets.only(top: f(3)), color: _Palette.orange),
        pw.SizedBox(height: f(7)),

        // order number + map code
        pw.Container(
          padding: pw.EdgeInsets.all(f(6)),
          decoration: pw.BoxDecoration(
            color: _Palette.softBlue,
            borderRadius: pw.BorderRadius.circular(f(7)),
          ),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('رقم الطلب', style: st(7.5, color: _Palette.muted)),
                    pw.Text('#${s.orderNumber}', style: st(17, strong: true, color: _Palette.blue)),
                    if (s.dateText.isNotEmpty) pw.Text(s.dateText, style: st(7.5, color: _Palette.muted)),
                  ],
                ),
              ),
              if (s.mapUrl.isNotEmpty)
                pw.Column(children: [
                  pw.Container(
                    padding: pw.EdgeInsets.all(f(2)),
                    color: PdfColors.white,
                    child: pw.BarcodeWidget(
                      barcode: pw.Barcode.qrCode(),
                      data: s.mapUrl,
                      width: f(46),
                      height: f(46),
                      color: _Palette.ink,
                    ),
                  ),
                  pw.Text('امسح للموقع', style: st(6.5, color: _Palette.muted)),
                ]),
            ],
          ),
        ),
        dashed(),

        // student
        pw.Text('معلومات الطالب', style: st(9, strong: true, color: _Palette.cyan)),
        field('الاسم', s.studentName),
        field('الموبايل', s.studentPhone),
        field('المنطقة', s.area),
        field('أقرب نقطة دالة', s.landmark),
        if (locationLine.isNotEmpty) pw.Text(locationLine, style: st(7.5, color: _Palette.muted)),
        if (s.note.isNotEmpty)
          pw.Container(
            margin: pw.EdgeInsets.only(top: f(3)),
            padding: pw.EdgeInsets.all(f(4)),
            decoration: pw.BoxDecoration(color: _Palette.softCyan, borderRadius: pw.BorderRadius.circular(f(5))),
            child: pw.Text('ملاحظة: ${s.note}', style: st(8)),
          ),
        dashed(),

        // items
        pw.Row(children: [
          pw.Expanded(child: pw.Text('المادة', style: st(7.5, color: _Palette.muted))),
          pw.Text('العدد × السعر', style: st(7.5, color: _Palette.muted)),
        ]),
        for (final item in s.items)
          pw.Padding(
            padding: pw.EdgeInsets.symmetric(vertical: f(2)),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(item.name, style: st(9, strong: true)),
                      if (item.note.isNotEmpty) pw.Text(item.note, style: st(7.5, color: _Palette.muted)),
                    ],
                  ),
                ),
                pw.SizedBox(width: f(4)),
                pw.Text('${item.qty} × ${money(item.unit)}', style: st(8.5)),
              ],
            ),
          ),
        dashed(),

        // totals
        row('مجموع المواد', money(s.subtotal)),
        if (s.discount > 0) row('الخصم', '- ${money(s.discount)}', color: PdfColor.fromHex('#178A4C')),
        row('أجور التوصيل', s.delivery > 0 ? money(s.delivery) : 'مجاناً'),
        pw.SizedBox(height: f(4)),
        pw.Container(
          padding: pw.EdgeInsets.symmetric(vertical: f(6), horizontal: f(8)),
          decoration: pw.BoxDecoration(color: _Palette.blue, borderRadius: pw.BorderRadius.circular(f(7))),
          child: pw.Row(children: [
            pw.Expanded(
              child: pw.Text(s.paid ? 'المجموع (مدفوع)' : 'المطلوب من الطالب',
                  style: st(9, strong: true, color: PdfColors.white)),
            ),
            pw.Text(money(s.total), style: st(13, strong: true, color: PdfColors.white)),
          ]),
        ),
        pw.SizedBox(height: f(3)),
        pw.Text('الدفع: ${s.paymentLabel}', style: st(7.5, color: _Palette.muted)),
        pw.SizedBox(height: f(8)),
        pw.Center(child: pw.Text('شكراً لاختيارك منصة آلين', style: st(9, strong: true, color: _Palette.blue))),
        pw.Center(child: pw.Text('alinplatform.com', style: st(7.5, color: _Palette.muted))),

        // cut line + courier stub
        pw.SizedBox(height: f(8)),
        pw.Row(children: [
          pw.Expanded(
            child: pw.Container(
              decoration: pw.BoxDecoration(
                border: pw.Border(bottom: pw.BorderSide(color: _Palette.muted, width: 0.8, style: pw.BorderStyle.dashed)),
              ),
            ),
          ),
          pw.Padding(
            padding: pw.EdgeInsets.symmetric(horizontal: f(4)),
            child: pw.Text('قص هنا', style: st(7, color: _Palette.muted)),
          ),
          pw.Expanded(
            child: pw.Container(
              decoration: pw.BoxDecoration(
                border: pw.Border(bottom: pw.BorderSide(color: _Palette.muted, width: 0.8, style: pw.BorderStyle.dashed)),
              ),
            ),
          ),
        ]),
        pw.SizedBox(height: f(6)),
        pw.Container(
          padding: pw.EdgeInsets.all(f(6)),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: _Palette.orange, width: 1),
            borderRadius: pw.BorderRadius.circular(f(7)),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Row(children: [
                pw.Expanded(child: pw.Text('نسخة المندوب', style: st(9, strong: true, color: _Palette.blue))),
                pw.Text('#${s.orderNumber}', style: st(9, strong: true)),
              ]),
              field('الطالب', s.studentName),
              field('الموبايل', s.studentPhone),
              if (s.courierName.isNotEmpty) field('المندوب', s.courierName),
              row(s.paid ? 'مدفوع — لا يستلم شي' : 'يستلم من الطالب', money(s.toCollect), strong: true),
              pw.SizedBox(height: f(10)),
              pw.Row(children: [
                pw.Expanded(child: pw.Text('توقيع المستلم ..............', style: st(7.5, color: _Palette.muted))),
                pw.Text('التاريخ ........', style: st(7.5, color: _Palette.muted)),
              ]),
            ],
          ),
        ),
      ],
    ),
  );

  final format = roll
      ? PdfPageFormat.roll80.copyWith(marginLeft: 4 * PdfPageFormat.mm, marginRight: 4 * PdfPageFormat.mm, marginTop: 4 * PdfPageFormat.mm, marginBottom: 6 * PdfPageFormat.mm)
      : PdfPageFormat.a5.copyWith(marginLeft: 12 * PdfPageFormat.mm, marginRight: 12 * PdfPageFormat.mm, marginTop: 10 * PdfPageFormat.mm, marginBottom: 10 * PdfPageFormat.mm);
  doc.addPage(
    pw.Page(
      pageFormat: format,
      // The roll grows with the order; A5 has a fixed height, so a long
      // order is scaled down to keep totals and the courier stub on the page.
      build: (_) => roll
          ? body
          : pw.FittedBox(
              fit: pw.BoxFit.scaleDown,
              alignment: pw.Alignment.topCenter,
              child: pw.SizedBox(width: format.availableWidth, child: body),
            ),
    ),
  );
  return doc.save();
}

/// Asks which paper, then opens the print dialog.
Future<void> printAlinOrderSlip(AlinOrderSlip slip, AlinSlipPaper paper) =>
    Printing.layoutPdf(
      name: 'وصل طلب ${slip.orderNumber}',
      format: paper == AlinSlipPaper.roll80 ? PdfPageFormat.roll80 : PdfPageFormat.a5,
      onLayout: (_) => buildAlinOrderSlipPdf(slip, paper: paper),
    );
