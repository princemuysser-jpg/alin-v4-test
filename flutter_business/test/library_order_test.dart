import 'package:alin_business/core/library_flow.dart';
import 'package:alin_business/widgets/library_order_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> order(
  String status, {
  bool delivery = false,
  bool paid = false,
  String? reason,
}) => {
  'id': 'O1',
  'order_number': 'AL-2612181030-01',
  'status': status,
  'kind': 'booklet',
  'title': 'ملزمة الرياضيات للسادس الإعدادي الفصل الأول والثاني',
  'student_name': 'طالب باسم ثلاثي طويل جداً',
  'student_phone': '07700000000',
  'qty': 2,
  'total': 17000,
  'library_profit': 1500,
  'payment_status': paid ? 'paid' : 'cod_pending',
  'fulfillment_type': delivery ? 'home_delivery' : 'pickup',
  'delivery_type': delivery ? 'courier' : 'library',
  'notes': 'رجاءً طباعة ملونة',
  'library_note': 'تم الاتصال',
  'cancellation_reason': reason,
};

void main() {
  group('LibraryFlow', () {
    test('pickup orders go new → preparing → ready → handed over', () {
      expect(LibraryFlow.next(order('new'))!.nextStatus, 'processing');
      expect(LibraryFlow.next(order('accepted'))!.nextStatus, 'processing');
      expect(LibraryFlow.next(order('printing'))!.nextStatus, 'ready');
      final last = LibraryFlow.next(order('ready'))!;
      expect(last.nextStatus, 'completed');
      expect(last.finishes, isTrue);
      expect(LibraryFlow.next(order('completed')), isNull);
    });

    test('the courier hands over home deliveries', () {
      expect(LibraryFlow.next(order('new', delivery: true))!.nextStatus, 'processing');
      expect(LibraryFlow.next(order('ready', delivery: true)), isNull);
      expect(LibraryFlow.next(order('assigned', delivery: true)), isNull);
      expect(LibraryFlow.canCancel(order('assigned', delivery: true)), isFalse);
      expect(LibraryFlow.label(order('out_for_delivery', delivery: true)), 'توصيل: ويا المندوب');
    });

    test('labels are Arabic', () {
      expect(LibraryFlow.label(order('ready')), 'جاهز ينتظر الطالب');
      expect(LibraryFlow.label(order('pending_admin')), 'جديد');
    });
  });

  group('LibraryOrderCard', () {
    Future<List<String>> pump(
      WidgetTester tester,
      Map<String, dynamic> o,
      Size size, {
      double textScale = 1,
      bool busy = false,
    }) async {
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
                padding: const EdgeInsets.all(12),
                children: [
                  LibraryOrderCard(
                    order: o,
                    busy: busy,
                    profitLabel: 'ربحك',
                    noteLabel: 'ملاحظة المكتبة',
                    canPreview: const ['processing', 'printing', 'ready'].contains(o['status']),
                    onStep: (s) => events.add('step:${s.nextStatus}'),
                    onCancel: () => events.add('cancel'),
                    onNote: () => events.add('note'),
                    onPreview: () => events.add('preview'),
                    onCall: () => events.add('call'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ));
      if (busy) {
        await tester.pump();
      } else {
        await tester.pumpAndSettle();
      }
      return events;
    }

    for (final status in ['new', 'processing', 'ready', 'completed', 'cancelled']) {
      for (final delivery in [false, true]) {
        for (final size in const [Size(340, 1200), Size(1000, 1200)]) {
          testWidgets('$status delivery=$delivery at ${size.width.toInt()}', (tester) async {
            final o = order(status, delivery: delivery, reason: status == 'cancelled' ? 'الطالب ما جاء' : null);
            final events = await pump(tester, o, size);
            expect(tester.takeException(), isNull);
            final step = LibraryFlow.next(o);
            if (step != null) {
              await tester.tap(find.text(step.label));
              expect(events, ['step:${step.nextStatus}']);
            } else {
              expect(find.byType(FilledButton), findsNothing);
            }
          });
        }
      }
    }

    testWidgets('large text with every extra', (tester) async {
      final events = await pump(tester, order('ready'), const Size(340, 1800), textScale: 1.6);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('معاينة وطباعة'));
      await tester.tap(find.text('ملاحظة'));
      await tester.tap(find.text('إلغاء'));
      await tester.tap(find.byTooltip('اتصال بالطالب'));
      expect(events, ['preview', 'note', 'cancel', 'call']);
    });

    testWidgets('paid pickup says paid', (tester) async {
      await pump(tester, order('ready', paid: true), const Size(412, 1200));
      expect(find.text('مدفوع'), findsOneWidget);
    });

    testWidgets('busy locks the buttons', (tester) async {
      final events = await pump(tester, order('new'), const Size(412, 1200), busy: true);
      await tester.tap(find.byType(FilledButton));
      await tester.tap(find.text('إلغاء'));
      expect(events, isEmpty);
    });
  });
}
