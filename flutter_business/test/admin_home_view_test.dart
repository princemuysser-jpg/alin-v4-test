import 'package:alin_business/widgets/admin_home_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 18, 12);

  Map<String, dynamic> order(int i, String status) => {
    'id': 'O$i',
    'order_number': 'AL-261218103000-01-ab$i',
    'student_name': 'طالب باسم ثلاثي طويل $i',
    'title': 'ملزمة الثالث وزاريات الفصل (الاول، الثاني، الثالث)',
    'delivery_area': i.isEven ? 'الأسرى والمفقودين' : '',
    'total': 11500 * i,
    'status': status,
  };

  Future<List<String>> pump(
    WidgetTester tester,
    Size size, {
    int taskCount = 5,
    num? owed = 145000,
    List<num>? sales,
    double textScale = 1,
  }) async {
    final events = <String>[];
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery(
            data: MediaQueryData(
              size: size,
              textScaler: TextScaler.linear(textScale),
            ),
            child: Scaffold(
              body: AdminHomeView(
                now: now,
                tasks: [
                  for (var i = 0; i < taskCount; i++)
                    AdminHomeTask(
                      icon: Icons.schedule_rounded,
                      accent: Colors.teal,
                      title: '$i طلبات جاهزة وما انستلمت',
                      detail: 'صارلها يومين أو أكثر بدون حركة',
                      action: 'شوفها',
                      onTap: () => events.add('task$i'),
                    ),
                ],
                groupedOrders: [
                  order(1, 'new'),
                  order(2, 'printing'),
                  order(3, 'ready'),
                  order(4, 'out_for_delivery'),
                  order(5, 'completed'),
                ],
                weekProfit: 88200,
                salesByDay: sales ?? const [42000, 0, 56000, 35500, 63000, 49000, 21000],
                totalSales: 12345000,
                owedToPlatform: owed,
                owedByPlatform: owed,
                onOpenOrders: (filter) => events.add('orders:$filter'),
                onOpenOrder: (row) => events.add('order:${row['id']}'),
                onOpenFinance: () => events.add('finance'),
                statusLabel: (status) => status,
              ),
            ),
          ),
        ),
      ),
    );
    return events;
  }

  Future<void> scrollThrough(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -350));
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
  }

  for (final size in const [
    Size(340, 700), Size(412, 915), Size(768, 1024),
    Size(1000, 720), Size(1440, 900),
  ]) {
    testWidgets('home lays out without overflow at ${size.width}', (tester) async {
      await pump(tester, size);
      expect(tester.takeException(), isNull);
      expect(find.text('عندك 5 شغلات تنتظرك'), findsOneWidget);
      await scrollThrough(tester);
    });
  }

  testWidgets('home survives larger system text', (tester) async {
    await pump(tester, const Size(412, 915), textScale: 1.3);
    expect(tester.takeException(), isNull);
    await scrollThrough(tester);
  });

  testWidgets('quiet day shows no task list and no chart', (tester) async {
    await pump(tester, const Size(1440, 1600), taskCount: 0,
      sales: List<num>.filled(7, 0));
    expect(tester.takeException(), isNull);
    expect(find.text('كل شي ماشي، ماكو شي ينتظرك'), findsOneWidget);
    expect(find.text('ماكو طلبات مستلمة بآخر 7 أيام'), findsOneWidget);
  });

  testWidgets('missing balances are never shown as zero', (tester) async {
    await pump(tester, const Size(1440, 1600), owed: null);
    expect(find.text('غير متوفر'), findsNWidgets(2));
  });

  testWidgets('buttons report the right destination', (tester) async {
    final events = await pump(tester, const Size(1440, 1600));
    await tester.tap(find.text('شوفها').first);
    await tester.tap(find.text('بالطريق'));
    await tester.tap(find.text('افتح المالية'));
    await tester.tap(find.text('كل الطلبات'));
    await tester.tap(find.text('طالب باسم ثلاثي طويل 3'));
    expect(events, ['task0', 'orders:delivering', 'finance', 'orders:all', 'order:O3']);
  });
}
