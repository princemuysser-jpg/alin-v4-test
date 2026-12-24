import 'dart:io';

import 'package:alin_business/core/alin_order_slip.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

void main() {
  test('export sample slips', () async {
    final dir = Platform.environment['SLIP_FONT_DIR'] ?? '/tmp/fonts';
    final regular = pw.Font.ttf(File('$dir/Cairo-Regular.ttf').readAsBytesSync().buffer.asByteData());
    final bold = pw.Font.ttf(File('$dir/Cairo-Bold.ttf').readAsBytesSync().buffer.asByteData());
    final order = {
      'order_number': 'AL-1047',
      'created_at': DateTime.now().toUtc().toIso8601String(),
      'student_name': 'علي حسين',
      'student_phone': '07701234521',
      'delivery_area': 'عرفة',
      'delivery_landmark': 'قرب جامع النور',
      'delivery_location_url': 'https://www.google.com/maps?q=35.47,44.39',
      'delivery_location_accuracy': 28,
      'payment_method': 'cash',
      'notes': 'رجاءً اتصل قبل الوصول',
      '_group_total': 14500,
      '_items': [
        {'kind': 'booklet', 'title': 'ملزمة الثالث وزاريات', 'teacher_name': 'أ. مصطفى نعمت', 'qty': 1, 'unit_price': 7000, 'total': 9000, 'delivery_fee': 2000},
        {'kind': 'product', 'title': 'دفتر سلك', 'qty': 2, 'unit_price': 1500, 'total': 3000},
        {'kind': 'gift', 'title': 'كوب هدية', 'qty': 1, 'unit_price': 2500, 'total': 2500},
      ],
    };
    final slip = AlinOrderSlip.fromOrder(order, courierName: 'حيدر');
    for (final paper in AlinSlipPaper.values) {
      final bytes = await buildAlinOrderSlipPdf(slip, paper: paper, regularFont: regular, boldFont: bold);
      File('/tmp/slip-${paper.name}.pdf').writeAsBytesSync(bytes);
    }
  });
}
