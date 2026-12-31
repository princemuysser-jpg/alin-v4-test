import 'package:alin_flutter/core/support_contact.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('finds the number inside a sentence and in every usual form', () {
    for (final raw in [
      'للتواصل مع الاداره عن طريق الواتساب من خلال الرقم 07701234567',
      '07701234567', '7701234567', '+964 770 123 4567', '009647701234567', '0770-123-4567', '٠٧٧٠١٢٣٤٥٦٧',
      '+96407701234567',
    ]) {
      expect(supportWhatsappNumber(raw), '9647701234567', reason: raw);
    }
    for (final raw in ['', 'قريباً', '12345', '077012345']) {
      expect(supportWhatsappNumber(raw), '', reason: raw);
    }
    expect(supportLocalNumber('9647701234567'), '07701234567');
  });

  test('message carries the name and the order number', () {
    final text = supportMessage(SupportTopic.order, name: 'علي', orderNumber: 'AL-1');
    expect(text, contains('علي'));
    expect(text, contains('رقم الطلب: AL-1'));
    expect(supportMessage(SupportTopic.item, name: 'علي', orderNumber: 'AL-1'), isNot(contains('AL-1')));
    expect(supportUri('9647701234567', text).queryParameters['text'], text);
  });

  test('open orders come first, else the latest one', () {
    Map<String, dynamic> o(String n, String s, String d) => {'order_number': n, 'status': s, 'created_at': d};
    expect(
      supportOrders([o('A', 'completed', '2026-12-03'), o('B', 'new', '2026-12-01'), o('C', 'assigned', '2026-12-02')])
          .map((e) => e['order_number']),
      ['C', 'B'],
    );
    expect(supportOrders([o('A', 'completed', '2026-12-01'), o('B', 'cancelled', '2026-12-02')]).single['order_number'], 'B');
    expect(supportOrders([]), isEmpty);
  });
}
