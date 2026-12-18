import 'package:alin_business/screens/admin_tools_screen.dart';
import 'package:alin_business/widgets/admin_tools_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 18);

  test('active coupons skip disabled and expired ones', () {
    expect(
      AdminToolsScreen.activeCoupons([
        {'status': 'active'},
        {'status': 'active', 'expires_at': '2027-01-01'},
        {'status': 'active', 'expires_at': '2026-12-01'},
        {'status': 'inactive'},
        {},
      ], now),
      3,
    );
  });

  test('active delivery areas', () {
    expect(
      AdminToolsScreen.activeAreas([
        {'active': true},
        {'status': 'active'},
        {'active': false, 'status': 'inactive'},
      ]),
      2,
    );
  });

  for (final size in const [Size(360, 2000), Size(1300, 1200)]) {
    for (final scale in const [1.0, 1.6]) {
      testWidgets('tools lay out at ${size.width.toInt()} x$scale', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final taps = <String>[];
        AdminTool tool(String title, {String? status}) => AdminTool(
          icon: Icons.settings_rounded,
          title: title,
          subtitle: 'وصف طويل نوعاً ما حتى نتأكد إنه ينكسر سطرين بدون مشاكل',
          status: status,
          statusColor: Colors.teal,
          onTap: () => taps.add(title),
        );
        await tester.pumpWidget(MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: MediaQuery(
              data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
              child: Scaffold(
                body: AdminToolsView(groups: [
                  AdminToolGroup('البيع والتوصيل', 'شنو يوصل للطالب', [
                    tool('استقبال الطلبات', status: 'الطلبات مفتوحة'),
                    tool('أسعار التوصيل', status: '12 منطقة فعّالة'),
                  ]),
                  AdminToolGroup('التسويق', 'العروض', [tool('العروض والكوبونات')]),
                  AdminToolGroup('النظام', 'الإعدادات', [tool('الهوية البصرية')]),
                ]),
              ),
            ),
          ),
        ));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('أسعار التوصيل'));
        expect(taps, ['أسعار التوصيل']);
        expect(find.text('الطلبات مفتوحة'), findsOneWidget);
      });
    }
  }
}
