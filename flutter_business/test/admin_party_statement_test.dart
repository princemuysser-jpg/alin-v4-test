import 'package:alin_business/data/business_repository.dart';
import 'package:alin_business/screens/admin_party_statement_screen.dart';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Map<String, dynamic> summary() => {
  'ok': true, 'role': 'teacher', 'gross': 505000.00, 'earned': 101762.00,
  'settled': 74000.00, 'party_id': 'T1', 'remaining': 27762.00, 'debt_total': 0,
  'party_name': 'استاذ مصطفى نعمت',
  'settlements': [
    for (var i = 0; i < 4; i++)
      {'id': 'S$i', 'note': null, 'amount': 7000.0 * (i + 1), 'status': 'paid',
       'party_id': 'T1', 'created_at': '2026-12-2${i}T11:16:52.277735+00:00',
       'party_role': 'teacher', 'reversed_from': null, 'payment_method': 'cash',
       'receipt_number': 'RC-26122611165$i'},
  ],
  'orders_count': 57, 'book_orders_count': 0, 'book_supply_total': 0,
  'book_supply_pending': 0, 'book_supply_settled': 0,
};

List<Map<String, dynamic>> ledger() => [
  for (var i = 0; i < 80; i++)
    {'id': 'L$i', 'order_id': 'O$i', 'student_name': i.isEven ? 'علي حسين' : null, 'order_number': 'AL-$i', 'title': 'ملزمة $i',
     'total': 9000, 'merchandise_total': 7000, 'delivery_fee': 2000, 'alin': 1000,
     'admin': 0, 'teacher': i.isEven ? 1785.5 : '1785', 'teacher_id': 'T1',
     'library': null, 'library_id': null, 'courier': 2000, 'courier_id': 'C1',
     'delegate': null, 'delegate_id': null, 'collector_role': 'courier',
     'collector_id': 'C1', 'collector_debt': 9000, 'status': 'completed',
     'settlement_status': i < 40 ? 'settled' : 'pending', 'supplier': null,
     'supplier_id': null, 'supplier_type': null, 'supplier_name': null,
     'supplier_settlement_status': null,
     'created_at': '2026-12-${(i % 25 + 1).toString().padLeft(2, '0')}T10:00:00+00:00',
     'settled_at': null},
];

void main() {
  for (final size in const [Size(390, 844), Size(1280, 800)]) {
    testWidgets('statement renders at ${size.width}', (tester) async {
      tester.view.physicalSize = size * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final repo = BusinessRepository(SupabaseClient('http://localhost', 'k', authOptions: const AuthClientOptions(autoRefreshToken: false)));
      await tester.pumpWidget(MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: AdminPartyStatementScreen(
            repository: repo,
            account: const {'id': 'T1', 'role': 'teacher', 'name': 'استاذ'},
            debugLoader: () async => [summary(), ledger()],
          ),
        ),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
      expect(find.textContaining('حركات الطلبات'), findsOneWidget);
      expect(find.textContaining('الطالب: علي حسين'), findsWidgets);
      await tester.drag(find.byType(ListView), const Offset(0, -3000));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('long statement prints across pages without freezing', (tester) async {
    tester.view.physicalSize = const Size(390, 844) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    pw.Font font(String name) => pw.Font.ttf(
      File('/usr/share/fonts/truetype/dejavu/$name.ttf').readAsBytesSync().buffer.asByteData(),
    );
    final fonts = (font('DejaVuSans'), font('DejaVuSans-Bold'));
    Uint8List? bytes;
    final repo = BusinessRepository(SupabaseClient('http://localhost', 'k', authOptions: const AuthClientOptions(autoRefreshToken: false)));
    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: AdminPartyStatementScreen(
          repository: repo,
          account: const {'id': 'T1', 'role': 'teacher', 'name': 'استاذ'},
          debugLoader: () async => [summary(), [...ledger(), ...ledger(), ...ledger()]],
          debugPdfFonts: fonts,
          debugOnPdf: (b) => bytes = b,
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.runAsync(() async {
      await tester.tap(find.text('طباعة كشف PDF'));
      for (var i = 0; i < 100 && bytes == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    });
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(bytes, isNotNull);
    expect(bytes!.length, greaterThan(1000));
  });
}
