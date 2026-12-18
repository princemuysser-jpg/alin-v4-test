import 'package:alin_business/core/business_report.dart';
import 'package:alin_business/widgets/admin_reports_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final now = DateTime(2026, 12, 18, 12);

Map<String, dynamic> row(
  String id, {
  String status = 'completed',
  num total = 10000,
  num fee = 0,
  num profit = 1000,
  num qty = 1,
  String kind = 'booklet',
  String item = 'B1',
  String title = 'ملزمة الرياضيات للسادس',
  String? group,
  DateTime? created,
  DateTime? delivered,
  String library = 'L1',
  String? courier,
  String area = '',
  String? reason,
}) => {
  'id': id,
  'status': status,
  'total': total,
  'delivery_fee': fee,
  'platform_profit': profit,
  'qty': qty,
  'kind': kind,
  'item_id': item,
  'title': title,
  'checkout_group_id': group ?? 'G$id',
  'created_at': (created ?? now).toIso8601String(),
  'completed_at': status == 'completed'
      ? (delivered ?? created ?? now).toIso8601String()
      : null,
  'library_id': library,
  'courier_id': courier,
  'delivery_area': area,
  'cancellation_reason': reason,
};

List<Map<String, dynamic>> sample() => [
  row('1', total: 13000, fee: 3000, courier: 'C1', area: 'القادسية', qty: 2),
  row('2', total: 7000, group: 'G1', item: 'B2', title: 'ملزمة الفيزياء'),
  row('3', status: 'out_for_delivery', total: 9000),
  row('4', status: 'cancelled', reason: 'الطالب غيّر رأيه'),
  row('5', status: 'rejected'),
  row('6', created: now.subtract(const Duration(days: 40)), delivered: now.subtract(const Duration(days: 40))),
  row('7', kind: 'product', item: 'P1', title: 'دفتر', total: 2000, profit: 300),
  // Ordered last month, delivered today: a sale today.
  row('8', created: now.subtract(const Duration(days: 20)), delivered: now),
];

void main() {
  group('BusinessReport', () {
    test('sales are delivered goods without delivery fee, on delivery day', () {
      final r = BusinessReport.build(sample(), period: 'today', now: now);
      // 10000 (13000-3000) + 7000 + 2000 + 10000 (row 8)
      expect(r.sales, 29000);
      expect(r.deliveryFees, 3000);
      expect(r.profit, 3300);
      expect(r.bookletSales, 27000);
      expect(r.productSales, 2000);
    });

    test('orders count checkouts placed in the period', () {
      final r = BusinessReport.build(sample(), period: 'today', now: now);
      // groups G1(1,2), G3, G4, G5, G7 ; 6 and 8 were placed earlier.
      expect(r.ordersPlaced, 5);
      expect(r.ordersCancelled, 2);
      expect(r.ordersDelivered, 3);
      expect(r.deliveryRate, closeTo(3 / 5, 1e-9));
    });

    test('all time includes older sales and twelve monthly bars', () {
      final r = BusinessReport.build(sample(), period: 'all', now: now);
      expect(r.sales, 39000);
      expect(r.bars, hasLength(12));
      expect(r.bars.last.value, 29000);
      expect(r.bars[10].value, 10000);
    });

    test('month has one bar per day so far', () {
      final r = BusinessReport.build(sample(), period: 'month', now: now);
      expect(r.bars, hasLength(18));
      expect(r.bars.last.label, '18/12');
    });

    test('rankings', () {
      final r = BusinessReport.build(
        sample(),
        period: 'today',
        now: now,
        nameOf: (id) => {'L1': 'مكتبة النور', 'C1': 'حيدر'}[id] ?? id,
      );
      expect(r.topItems.first.key, 'B1');
      expect(r.topItems.first.count, 3);
      expect(r.topLibraries.single.label, 'مكتبة النور');
      expect(r.topLibraries.single.count, 3);
      expect(r.topCouriers.single.label, 'حيدر');
      expect(r.topAreas.single.label, 'القادسية');
      expect(r.cancelReasons.map((e) => e.label),
          containsAll(['الطالب غيّر رأيه', 'رفض المندوب أو المكتبة']));
    });

    test('empty input', () {
      final r = BusinessReport.build(const [], period: 'week', now: now);
      expect(r.sales, 0);
      expect(r.deliveryRate, isNull);
      expect(r.averageOrder, isNull);
      expect(r.bars, hasLength(7));
    });
  });

  group('AdminReportsView', () {
    Future<void> pump(
      WidgetTester tester,
      Size size, {
      double textScale = 1,
      List<Map<String, dynamic>>? orders,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery(
            data: MediaQueryData(
              size: size,
              textScaler: TextScaler.linear(textScale),
            ),
            child: Scaffold(
              body: AdminReportsView(
                orders: orders ?? sample(),
                nameOf: (id) => 'اسم طويل جداً للحساب $id',
                now: now,
              ),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
    }

    for (final size in const [Size(390, 3600), Size(1440, 2400)]) {
      testWidgets('lays out at ${size.width.toInt()}', (tester) async {
        await pump(tester, size);
        expect(tester.takeException(), isNull);
        expect(find.text('الأكثر مبيعاً'), findsOneWidget);
        for (final p in ['اليوم', 'آخر 7 أيام', 'كل الفترات']) {
          final chip = find.widgetWithText(ChoiceChip, p);
          await tester.ensureVisible(chip);
          await tester.pumpAndSettle();
          await tester.tap(chip);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      });
    }

    testWidgets('large text on a phone', (tester) async {
      await pump(tester, const Size(360, 4400), textScale: 1.6);
      expect(tester.takeException(), isNull);
    });

    testWidgets('no orders', (tester) async {
      await pump(tester, const Size(390, 3000), orders: const []);
      expect(tester.takeException(), isNull);
      expect(find.text('ماكو مبيعات مسلّمة بهالفترة'), findsOneWidget);
    });
  });
}
