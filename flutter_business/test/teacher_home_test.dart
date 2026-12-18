import 'package:alin_business/core/teacher_summary.dart';
import 'package:alin_business/widgets/teacher_home_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final now = DateTime(2026, 12, 18, 12);

Map<String, dynamic> sale(String title, {num qty = 1, num profit = 1500, String status = 'completed', DateTime? at}) => {
  'title': title,
  'qty': qty,
  'teacher_profit': profit,
  'status': status,
  'updated_at': (at ?? now).toIso8601String(),
};

final booklets = <Map<String, dynamic>>[
  {'title': 'ملزمة الرياضيات', 'publish_status': 'published'},
  {'title': 'ملزمة الفيزياء', 'publish_status': 'review'},
  {'title': 'ملزمة الكيمياء بعنوان طويل جداً', 'publish_status': 'draft', 'status': 'rejected', 'admin_note': 'الصفحة 4 ناقصة، رجاءً ارفع الملف كامل'},
];

final orders = <Map<String, dynamic>>[
  sale('ملزمة الرياضيات', qty: 3),
  sale('ملزمة الرياضيات', at: DateTime(2026, 11, 2)),
  sale('ملزمة الفيزياء', profit: 1000),
  sale('ملزمة الفيزياء', status: 'cancelled'),
  sale('ملزمة الفيزياء', status: 'out_for_delivery'),
];

final settlements = <Map<String, dynamic>>[
  {'amount': 2000, 'status': 'paid'},
  {'amount': 9000, 'status': 'reversed'},
];

void main() {
  test('TeacherSummary counts delivered sales only', () {
    final s = TeacherSummary.build(booklets: booklets, orders: orders, settlements: settlements, now: now);
    expect(s.published, 1);
    expect(s.rejected, hasLength(1));
    expect(s.inReview, 1);
    expect(s.earned, 4000);
    expect(s.paid, 2000);
    expect(s.balance, 2000);
    expect(s.copiesThisMonth, 4);
    expect(s.profitThisMonth, 2500);
    expect(s.top.first.title, 'ملزمة الرياضيات');
    expect(s.top.first.copies, 4);
    expect(s.recent, hasLength(3));
  });

  test('balance never goes below zero', () {
    final s = TeacherSummary.build(booklets: const [], orders: const [], settlements: settlements, now: now);
    expect(s.balance, 0);
  });

  group('TeacherHomeView', () {
    Future<List<String>> pump(WidgetTester tester, Size size, {double textScale = 1, bool empty = false, num? official = 5000}) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final events = <String>[];
      await tester.pumpWidget(MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery(
            data: MediaQueryData(size: size, textScaler: TextScaler.linear(textScale)),
            child: Scaffold(
              body: ListView(
                padding: const EdgeInsets.all(13),
                children: [
                  TeacherHomeView(
                    name: 'مصطفى محمد نعمت الجبوري',
                    summary: TeacherSummary.build(
                      booklets: empty ? const [] : booklets,
                      orders: empty ? const [] : orders,
                      settlements: empty ? const [] : settlements,
                      now: now,
                    ),
                    officialBalance: official,
                    onUpload: () => events.add('upload'),
                    onOpenBooklets: () => events.add('booklets'),
                    onOpenOrders: () => events.add('orders'),
                    onOpenFinance: () => events.add('finance'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      return events;
    }

    for (final size in const [Size(360, 2600), Size(1200, 1800)]) {
      testWidgets('lays out at ${size.width.toInt()}', (tester) async {
        final events = await pump(tester, size);
        expect(tester.takeException(), isNull);
        expect(find.text('ملازم ترجعت إلك'), findsOneWidget);
        expect(find.textContaining('الصفحة 4 ناقصة'), findsOneWidget);
        await tester.tap(find.text('رفع ملزمة'));
        await tester.tap(find.text('مستحقك'));
        await tester.tap(find.text('كل المبيعات'));
        expect(events, ['upload', 'finance', 'orders']);
      });
    }

    testWidgets('large text', (tester) async {
      await pump(tester, const Size(360, 3600), textScale: 1.6);
      expect(tester.takeException(), isNull);
    });

    testWidgets('new teacher with nothing yet', (tester) async {
      await pump(tester, const Size(390, 2000), empty: true, official: null);
      expect(tester.takeException(), isNull);
      expect(find.text('ملازم ترجعت إلك'), findsNothing);
      expect(find.text('بعد ما انباعت نسخ'), findsOneWidget);
    });
  });
}
