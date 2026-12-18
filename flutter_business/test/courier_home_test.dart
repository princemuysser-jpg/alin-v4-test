import 'package:alin_business/core/courier_flow.dart';
import 'package:alin_business/widgets/courier_home_view.dart';
import 'package:alin_business/widgets/courier_order_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> order(String id, String status, {int items = 1}) => {
  'id': id,
  'order_number': 'AL-2612181030-$id',
  'status': status,
  'student_name': 'طالب باسم ثلاثي طويل جداً $id',
  'student_phone': '07700000000',
  'delivery_area': 'القادسية الأولى',
  'delivery_landmark': 'قرب جامع النور خلف المدرسة الابتدائية',
  'pickup_source_label': 'مكتبة النور للقرطاسية',
  'title': 'ملزمة الرياضيات للسادس الإعدادي الفصل الأول',
  '_group_key': 'g$id',
  '_group_total': 18500,
  '_courier_fee': 2000,
  '_items': [
    for (var i = 0; i < items; i++)
      {'title': 'مادة رقم $i بعنوان طويل', 'qty': 1, 'total': 5000},
  ],
};

void main() {
  group('CourierFlow', () {
    test('each step leads to the next', () {
      expect(CourierFlow.next('assigned')!.nextStatus, 'accepted');
      expect(CourierFlow.next('assigned')!.canReject, isTrue);
      expect(CourierFlow.next('accepted')!.nextStatus, 'picked_up');
      expect(CourierFlow.next('picked_up')!.nextStatus, 'out_for_delivery');
      final last = CourierFlow.next('out_for_delivery')!;
      expect(last.nextStatus, 'completed');
      expect(last.finishes, isTrue);
      expect(CourierFlow.next('completed'), isNull);
      expect(CourierFlow.next('ready'), isNull);
    });

    test('labels are Arabic, including ready', () {
      expect(CourierFlow.label('ready'), 'جاهز بالمكتبة');
      expect(CourierFlow.label('out_for_delivery'), 'بالطريق');
    });

    test('orders on the road come first', () {
      final statuses = ['assigned', 'accepted', 'out_for_delivery', 'picked_up'];
      statuses.sort((a, b) =>
          CourierFlow.urgency(a).compareTo(CourierFlow.urgency(b)));
      expect(statuses, ['out_for_delivery', 'picked_up', 'accepted', 'assigned']);
    });
  });

  Widget host(Widget child, Size size, {double textScale = 1}) => MaterialApp(
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: MediaQuery(
        data: MediaQueryData(size: size, textScaler: TextScaler.linear(textScale)),
        child: Scaffold(body: ListView(padding: const EdgeInsets.all(14), children: [child])),
      ),
    ),
  );

  Future<void> setSize(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  CourierOrderCard card(
    Map<String, dynamic> o,
    List<String> events, {
    bool busy = false,
    bool inArea = true,
  }) => CourierOrderCard(
    order: o,
    busy: busy,
    inArea: inArea,
    hasLocation: true,
    onStep: (s) => events.add('step:${s.nextStatus}'),
    onReject: () => events.add('reject'),
    onCall: () => events.add('call'),
    onWhatsApp: () => events.add('whatsapp'),
    onMap: () => events.add('map'),
    onWaze: () => events.add('waze'),
    onNote: () => events.add('note'),
    onCopyLocation: () => events.add('copy'),
  );

  group('CourierOrderCard', () {
    for (final status in ['assigned', 'accepted', 'picked_up', 'out_for_delivery', 'ready', 'completed']) {
      for (final size in const [Size(340, 1400), Size(412, 1400), Size(1000, 1400)]) {
        testWidgets('$status at ${size.width.toInt()}', (tester) async {
          await setSize(tester, size);
          final events = <String>[];
          await tester.pumpWidget(host(card(order('1', status, items: 3), events, inArea: false), size));
          expect(tester.takeException(), isNull);
          final step = CourierFlow.next(status);
          if (step != null) {
            await tester.tap(find.text(step.label));
            expect(events, ['step:${step.nextStatus}']);
          } else {
            expect(find.byType(FilledButton), findsNothing);
          }
          expect(find.text('رفض'), step?.canReject == true ? findsOneWidget : findsNothing);
        });
      }
    }

    testWidgets('large text and expanded items', (tester) async {
      await setSize(tester, const Size(340, 2400));
      final events = <String>[];
      await tester.pumpWidget(host(card(order('1', 'assigned', items: 4), events), const Size(340, 2400), textScale: 1.6));
      await tester.tap(find.text('4 مواد'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.textContaining('مادة رقم 3'), findsOneWidget);
      await tester.tap(find.byTooltip('اتصال'));
      await tester.tap(find.text('رفض'));
      expect(events, ['call', 'reject']);
    });

    testWidgets('busy card locks its buttons', (tester) async {
      await setSize(tester, const Size(412, 1400));
      final events = <String>[];
      await tester.pumpWidget(host(card(order('1', 'assigned'), events, busy: true), const Size(412, 1400)));
      await tester.tap(find.byType(FilledButton));
      await tester.tap(find.text('رفض'));
      expect(events, isEmpty);
    });
  });

  group('CourierHomeView', () {
    Future<List<String>> pump(WidgetTester tester, Size size, {double textScale = 1, bool empty = false}) async {
      await setSize(tester, size);
      final events = <String>[];
      await tester.pumpWidget(host(
        CourierHomeView(
          name: 'مندوب باسم طويل جداً جداً',
          availability: 'available',
          onAvailability: (v) => events.add('avail:$v'),
          owed: empty ? null : 1235000,
          earned: 48000,
          waiting: 2,
          onTheWay: 1,
          deliveredToday: 12,
          current: empty
              ? const []
              : [card(order('1', 'out_for_delivery'), events), card(order('2', 'assigned'), events)],
          openCount: empty ? 0 : 5,
          onOpenOrders: () => events.add('orders'),
          onOpenAccount: () => events.add('account'),
        ),
        size,
        textScale: textScale,
      ));
      await tester.pumpAndSettle();
      return events;
    }

    for (final size in const [Size(360, 2600), Size(412, 2600), Size(1200, 2000)]) {
      testWidgets('lays out at ${size.width.toInt()}', (tester) async {
        final events = await pump(tester, size);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('مشغول'));
        await tester.tap(find.text('كل الطلبات (5)'));
        await tester.tap(find.text('بذمتك للإدارة'));
        expect(events, ['avail:busy', 'orders', 'account']);
      });
    }

    testWidgets('large text', (tester) async {
      await pump(tester, const Size(360, 3600), textScale: 1.6);
      expect(tester.takeException(), isNull);
    });

    testWidgets('nothing to do and unknown balance', (tester) async {
      await pump(tester, const Size(412, 2000), empty: true);
      expect(tester.takeException(), isNull);
      expect(find.text('غير متوفر'), findsOneWidget);
      expect(find.textContaining('ماكو طلبات عليك هسه'), findsOneWidget);
    });
  });
}
