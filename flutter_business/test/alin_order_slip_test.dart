import 'dart:io';

import 'package:alin_business/core/alin_order_slip.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

Map<String, dynamic> _order() => {
  'order_number': 'A-1047',
  'created_at': '2026-12-23T13:10:00Z',
  'student_name': 'علي حسين',
  'student_phone': '07701234521',
  'delivery_area': 'عرفة',
  'delivery_landmark': 'قرب جامع النور',
  'delivery_location_url': 'https://www.google.com/maps?q=35.47,44.39',
  'delivery_location_accuracy': 28,
  'payment_method': 'cash',
  '_group_total': 12000,
  '_items': [
    {'kind': 'booklet', 'title': 'ملزمة الثالث وزاريات', 'teacher_name': 'أ. مصطفى نعمت', 'qty': 1, 'unit_price': 7000, 'total': 9000, 'delivery_fee': 2000},
    {'kind': 'product', 'title': 'دفتر سلك', 'qty': 2, 'unit_price': 1500, 'total': 3000},
  ],
};

void main() {
  test('one slip for booklets and products together', () {
    final s = AlinOrderSlip.fromOrder(_order(), courierName: 'حيدر');
    expect(s.orderNumber, 'A-1047');
    expect(s.items.length, 2);
    expect(s.items.first.note, 'أ. مصطفى نعمت');
    expect(s.items.last.qty, 2);
    expect(s.delivery, 2000);
    expect(s.subtotal, 10000);
    expect(s.total, 12000);
    expect(s.toCollect, 12000);
    expect(s.discount, 0);
    expect(s.paymentLabel, 'نقداً عند الاستلام');
    expect(s.dateText, isNotEmpty);
  });

  test('a paid order asks the courier to collect nothing', () {
    final o = _order()..['payment_status'] = 'paid'..['payment_method'] = 'zaincash';
    final s = AlinOrderSlip.fromOrder(o);
    expect(s.toCollect, 0);
    expect(s.paymentLabel, contains('زين كاش'));
  });

  test('map link is built from coordinates when no link is saved', () {
    final o = _order()
      ..remove('delivery_location_url')
      ..['delivery_latitude'] = 33.3
      ..['delivery_longitude'] = 44.4;
    expect(AlinOrderSlip.fromOrder(o).mapUrl, contains('33.3000000,44.4000000'));
  });

  test('slip prints on both papers', () async {
    final file = File('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
    final boldFile = File('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf');
    if (!file.existsSync() || !boldFile.existsSync()) {
      markTestSkipped('no test font on this machine');
      return;
    }
    final regular = pw.Font.ttf(file.readAsBytesSync().buffer.asByteData());
    final bold = pw.Font.ttf(boldFile.readAsBytesSync().buffer.asByteData());
    final slip = AlinOrderSlip.fromOrder(_order(), courierName: 'حيدر');
    for (final paper in AlinSlipPaper.values) {
      final bytes = await buildAlinOrderSlipPdf(slip, paper: paper, regularFont: regular, boldFont: bold);
      expect(bytes.length, greaterThan(1000));
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    }
  });
}
