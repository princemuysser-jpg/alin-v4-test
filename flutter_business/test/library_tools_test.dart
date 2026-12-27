import 'package:alin_business/core/library_tools.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Map<String, dynamic> o(String status, {String title = 'ملزمة', int qty = 1, String phone = '07701234567',
      String? at, bool delivery = false, num total = 7000, num profit = 700, bool paid = false}) => {
    'id': 'O', 'order_number': 'AL-261227-01-ab12', 'student_name': 'علي حسين', 'student_phone': phone,
    'title': title, 'qty': qty, 'status': status, 'total': total, 'library_profit': profit,
    'fulfillment_type': delivery ? 'home_delivery' : 'pickup', 'payment_status': paid ? 'paid' : 'cod_pending',
    'updated_at': at, 'delivered_at': at,
  };

  test('search by name, phone digits and order number', () {
    final order = o('ready');
    expect(LibraryTools.matches(order, 'علي'), isTrue);
    expect(LibraryTools.matches(order, '٤٥٦٧'), isTrue);
    expect(LibraryTools.matches(order, '1234567'), isTrue);
    expect(LibraryTools.matches(order, 'ab12'), isTrue);
    expect(LibraryTools.matches(order, 'زهراء'), isFalse);
    expect(LibraryTools.matches(order, '  '), isTrue);
  });

  test('print list groups titles still to prepare', () {
    final lines = LibraryTools.printList([
      o('new', title: 'أ', qty: 2), o('processing', title: 'أ'), o('printing', title: 'ب'),
      o('ready', title: 'أ'), o('completed', title: 'ب'), o('new', title: 'ج', qty: 0),
    ]);
    expect(lines.map((l) => '${l.title}:${l.copies}:${l.orders}'), ['أ:3:2', 'ب:1:1', 'ج:1:1']);
  });

  test('pickup code is the last four digits', () {
    expect(LibraryTools.pickupCode(o('ready', phone: '0770 123 4567')), '4567');
    expect(LibraryTools.pickupCode(o('ready', phone: '12')), '');
  });

  test('waiting days only for ready pickup orders', () {
    final now = DateTime(2026, 12, 27, 12);
    expect(LibraryTools.waitingDays(o('ready', at: DateTime(2026, 12, 24, 11).toIso8601String()), now), 3);
    expect(LibraryTools.waitingDays(o('ready', at: DateTime(2026, 12, 27, 9).toIso8601String()), now), 0);
    expect(LibraryTools.waitingDays(o('new', at: '2026-12-01T00:00:00'), now), isNull);
    expect(LibraryTools.waitingDays(o('ready', delivery: true, at: '2026-12-01T00:00:00'), now), isNull);
  });

  test('whatsapp numbers become international', () {
    expect(LibraryTools.whatsAppNumber('07701234567'), '9647701234567');
    expect(LibraryTools.whatsAppNumber('+964 770 123 4567'), '9647701234567');
    expect(LibraryTools.whatsAppNumber('7701234567'), '9647701234567');
    expect(LibraryTools.whatsAppNumber('123'), isNull);
    final uri = LibraryTools.readyMessage(o('ready'), 'مكتبة النور')!;
    expect(uri.host, 'wa.me');
    expect(uri.queryParameters['text'], contains('مكتبة النور'));
  });

  test('today counts handed orders and cash taken', () {
    final now = DateTime(2026, 12, 27, 18);
    final today = DateTime(2026, 12, 27, 10).toIso8601String();
    final day = LibraryTools.today([
      o('completed', at: today),
      o('completed', at: today, paid: true),
      o('completed', at: today, delivery: true),
      o('completed', at: DateTime(2026, 12, 26, 10).toIso8601String()),
      o('ready', at: today),
    ], now);
    expect(day.delivered, 3);
    expect(day.cash, 7000);
    expect(day.profit, 2100);
  });
}
