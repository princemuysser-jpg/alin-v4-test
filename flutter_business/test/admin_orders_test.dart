import 'package:alin_business/core/business_order_flow.dart';
import 'package:alin_business/core/business_order_list.dart';
import 'package:alin_business/widgets/admin_order_panel.dart';
import 'package:alin_business/widgets/admin_orders_view.dart';
import 'package:alin_business/widgets/courier_picker_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Map<String, dynamic> order(
    String status, {
    bool delivery = true,
    String courier = '',
    List<String>? items,
    int i = 1,
  }) {
    final base = {
      'id': 'O$i',
      'order_number': 'AL-261218103000-01-ab$i',
      'student_name': 'طالب باسم ثلاثي طويل $i',
      'student_phone': '07700000000',
      'title': 'ملزمة الثالث وزاريات الفصل (الاول، الثاني، الثالث)',
      'qty': 2,
      'total': 17000,
      'delivery_fee': delivery ? 3000 : 0,
      'courier_fee': delivery ? 2000 : 0,
      'platform_profit': 1500,
      'fulfillment_type': delivery ? 'home_delivery' : 'pickup',
      'delivery_area': 'الأسرى والمفقودين',
      'delivery_landmark': 'قرب مدرسة الأمل مقابل الصيدلية الجديدة',
      'delivery_location_url': 'https://www.google.com/maps?q=35,44',
      'courier_id': courier,
      'status': status,
      'cancellation_reason': status == 'rejected' ? 'العنوان بعيد' : '',
      'created_at': '2026-12-18T09:00:00Z',
      '_checkout_key': 'group:$i',
    };
    return {
      ...base,
      if (items != null)
        '_items': [for (final s in items) {...base, 'status': s}],
    };
  }

  group('next step', () {
    OrderAction? action(Map<String, dynamic> o) =>
        BusinessOrderFlow.next(o)?.action;

    test('delivery orders move through the courier', () {
      expect(action(order('new')), OrderAction.assignCourier);
      expect(action(order('pending_admin')), OrderAction.assignCourier);
      expect(action(order('processing')), OrderAction.assignCourier);
      final waiting = BusinessOrderFlow.next(order('assigned', courier: 'C1'))!;
      expect(waiting.action, OrderAction.assignCourier);
      expect(waiting.needsManager, isFalse);
      expect(BusinessOrderFlow.next(order('accepted', courier: 'C1'))!.target, 'picked_up');
      expect(BusinessOrderFlow.next(order('picked_up', courier: 'C1'))!.target, 'out_for_delivery');
      expect(BusinessOrderFlow.next(order('out_for_delivery', courier: 'C1'))!.target, 'completed');
      expect(action(order('rejected', courier: 'C1')), OrderAction.reassignCourier);
      expect(action(order('completed', courier: 'C1')), isNull);
      expect(action(order('cancelled')), isNull);
    });

    test('pickup orders never ask for a courier', () {
      expect(BusinessOrderFlow.next(order('new', delivery: false))!.target, 'processing');
      expect(BusinessOrderFlow.next(order('printing', delivery: false))!.target, 'ready');
      expect(BusinessOrderFlow.next(order('ready', delivery: false))!.target, 'completed');
      expect(action(order('rejected', delivery: false)), isNull);
    });

    test('the least advanced item leads the order', () {
      final mixed = order('ready', items: ['completed', 'new', 'ready']);
      expect(BusinessOrderFlow.leadStatus(mixed), 'new');
      expect(BusinessOrderFlow.leadStatus(
        order('completed', items: ['completed', 'cancelled'])), 'completed');
      expect(BusinessOrderFlow.leadStatus(
        order('rejected', items: ['rejected', 'rejected'])), 'rejected');
    });

    test('a courier cannot be changed after collection', () {
      expect(BusinessOrderFlow.canChangeCourier(order('accepted', courier: 'C1')), isTrue);
      expect(BusinessOrderFlow.canChangeCourier(order('picked_up', courier: 'C1')), isFalse);
      expect(BusinessOrderFlow.canChangeCourier(order('new', delivery: false)), isFalse);
    });

    test('area matching ignores spacing and the part after a dash', () {
      final o = {'delivery_area': 'رحيم  اوه – قرب الجامع'};
      expect(BusinessOrderFlow.coversArea({'areas': ['رحيم اوه']}, o), isTrue);
      expect(BusinessOrderFlow.coversArea({'area': 'عرفة'}, o), isFalse);
      expect(BusinessOrderFlow.coversArea({}, {'delivery_area': ''}), isTrue);
    });

    test('rejected filter finds rejected orders only', () {
      final rows = [order('rejected'), order('cancelled', i: 2), order('new', i: 3)];
      expect(BusinessOrderList.select(rows, filter: 'rejected').single['id'], 'O1');
    });
  });

  final rows = [
    order('new'),
    order('rejected', courier: 'C1', i: 2),
    order('printing', delivery: false, i: 3),
    order('out_for_delivery', courier: 'C1', items: ['out_for_delivery', 'out_for_delivery'], i: 4),
    order('completed', i: 5),
  ];

  Widget panel(Map<String, dynamic> o, List<String> events) => AdminOrderPanel(
    order: o,
    courierName: BusinessOrderFlow.courierId(o).isEmpty ? '' : 'مندوب تجريبي',
    libraryName: 'مكتبة النور',
    busy: false,
    statusLabel: (status) => status,
    onStep: (step) => events.add('panel:${step.action.name}'),
    onChangeCourier: () {},
    onChangeStatus: () {},
    onCancel: () => events.add('cancel'),
    onDetails: () {},
    onCall: () {},
    onMap: () {},
  );

  Future<List<String>> pump(
    WidgetTester tester,
    Size size, {
    List<Map<String, dynamic>>? orders,
    String filter = 'active',
    double textScale = 1,
    bool busy = false,
  }) async {
    final events = <String>[];
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery(
            data: MediaQueryData(size: size, textScaler: TextScaler.linear(textScale)),
            child: Scaffold(
              body: AdminOrdersView(
                orders: orders ?? rows,
                openCount: 3,
                countFor: (filter) => 3,
                filter: filter,
                dateFilter: 'all',
                sort: 'newest',
                cancelReason: 'all',
                cancelReasons: const ['العنوان بعيد وما يرد على الهاتف أبداً'],
                searchController: controller,
                selectedKey: null,
                busy: busy,
                statusLabel: (status) => status,
                placeOf: (o) => 'الأسرى والمفقودين',
                onFilter: (value) => events.add('filter:$value'),
                onSearch: (_) {},
                onDate: (_) {},
                onSort: (_) {},
                onCancelReason: (_) {},
                onReceipts: () => events.add('receipts'),
                onClear: () {},
                onSelect: (o, {required wide}) => events.add('select:${o['id']}:$wide'),
                onStep: (o, step) => events.add('${o['id']}:${step.action.name}'),
                panelBuilder: (o) => panel(o, events),
              ),
            ),
          ),
        ),
      ),
    );
    return events;
  }

  for (final size in const [
    Size(340, 700), Size(412, 915), Size(768, 1024),
    Size(1000, 720), Size(1100, 720), Size(1440, 900),
  ]) {
    testWidgets('orders lay out without overflow at ${size.width}', (tester) async {
      await pump(tester, size, filter: 'cancelled');
      expect(tester.takeException(), isNull);
      for (var i = 0; i < 4; i++) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -300));
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets('orders survive larger system text', (tester) async {
    await pump(tester, const Size(412, 2400), textScale: 1.3);
    expect(tester.takeException(), isNull);
    await pump(tester, const Size(1440, 1400), textScale: 1.3);
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone card has one button and opens the order', (tester) async {
    final events = await pump(tester, const Size(412, 2400));
    await tester.tap(find.text('عيّن مندوب'));
    await tester.tap(find.text('حوّله لغيره'));
    await tester.tap(find.text('صار جاهز'));
    await tester.tap(find.text('طالب باسم ثلاثي طويل 4'));
    expect(events, [
      'O1:assignCourier', 'O2:reassignCourier', 'O3:markReady', 'select:O4:false',
    ]);
  });

  testWidgets('wide list selects beside the panel', (tester) async {
    final events = await pump(tester, const Size(1440, 1400));
    await tester.tap(find.text('طالب باسم ثلاثي طويل 4'));
    await tester.tap(find.text('إلغاء الطلب'));
    expect(events, ['select:O4:true', 'cancel']);
  });

  testWidgets('buttons are locked while an action runs', (tester) async {
    final events = await pump(tester, const Size(412, 2400), busy: true);
    await tester.tap(find.text('عيّن مندوب'), warnIfMissed: false);
    expect(events.where((e) => e.contains('assign')), isEmpty);
  });

  testWidgets('empty list explains itself', (tester) async {
    await pump(tester, const Size(412, 915), orders: const []);
    expect(find.text('ماكو طلبات هنا'), findsOneWidget);
    await pump(tester, const Size(1440, 900), orders: const []);
    expect(find.text('ماكو طلبات هنا'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('panel renders every state on a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(340, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final o in [
      ...rows, order('assigned', courier: 'C1'), order('picked_up', courier: 'C1'),
      order('cancelled'), order('ready', delivery: false),
    ]) {
      await tester.pumpWidget(MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(30),
              children: [panel(o, [])],
            ),
          ),
        ),
      ));
      expect(tester.takeException(), isNull, reason: '${o['status']}');
    }
  });

  testWidgets('picker puts the refusing courier last and returns the choice', (tester) async {
    const choices = [
      CourierChoice(id: 'C1', name: 'الرافض', available: true, coversArea: true, openOrders: 0, isCurrent: true),
      CourierChoice(id: 'C3', name: 'بعيد', available: true, coversArea: false, openOrders: 0, isCurrent: false),
      CourierChoice(id: 'C2', name: 'قريب', available: true, coversArea: true, openOrders: 2, isCurrent: false),
    ];
    expect(
      CourierPickerDialog.ranked(choices, rejected: true).map((c) => c.id),
      ['C2', 'C3', 'C1'],
    );
    String? result;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            result = await showDialog<String>(
              context: context,
              builder: (_) => const CourierPickerDialog(
                title: 'حوّل الطلب لمندوب ثاني',
                subtitle: 'عرفة',
                choices: choices,
                rejected: true,
              ),
            );
          },
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حوّل الطلب'));
    await tester.pumpAndSettle();
    expect(result, isNull, reason: 'nothing is chosen in advance');
    await tester.tap(find.text('قريب'));
    await tester.pump();
    await tester.tap(find.text('حوّل الطلب'));
    await tester.pumpAndSettle();
    expect(result, 'C2');
  });
}
