// Renders the "store & content" admin pages with sample data into PNGs.
// Run with: flutter test --update-goldens test/content_shots_test.dart
@Tags(['shots'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:alin_business/data/business_repository.dart';
import 'package:alin_business/models/business_account.dart';
import 'package:alin_business/widgets/business_role_navigation.dart';
import 'package:alin_business/core/business_finance_parties.dart';
import 'package:alin_business/screens/admin_finance_v2_screen.dart';
import 'package:alin_business/screens/admin_party_statement_screen.dart';
import 'package:alin_business/widgets/admin_finance_view.dart';
import 'admin_money_test.dart' as money;
import 'package:alin_business/screens/admin_booklets_screen.dart';
import 'package:alin_business/screens/admin_teacher_courses_screen.dart';
import 'package:alin_business/screens/admin_books_screen.dart';
import 'package:alin_business/screens/admin_store_management_screen.dart';
import 'package:alin_business/widgets/admin_store_view.dart';
import 'package:alin_business/widgets/business_brand.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final products = [
  for (final p in [
    ('دفتر سلك ١٠٠ ورقة', 'stationery', 'دفاتر', 2500, 40, 'published'),
    ('قلم جاف أزرق', 'stationery', 'أقلام', 500, 3, 'published'),
    ('ورود شموع معطرة', 'gift', 'هدايا', 15000, 12, 'published'),
    ('حقيبة مدرسية', 'stationery', 'حقائب', 22000, 0, 'hidden'),
  ])
    {'id': 'P${p.$1.hashCode}', 'name': p.$1, 'title': p.$1, 'type': p.$2,
     'category': p.$3, 'price': p.$4, 'sale_price': null, 'stock': p.$5,
     'low_stock_limit': 5, 'status': p.$6, 'images': [], 'image_path': null,
     'created_at': '2026-12-20T10:00:00Z', 'delivery_time': '24 ساعة'},
];
final categories = [
  for (final c in [('C1', 'stationery', 'قرطاسية'), ('C2', 'gift', 'هدايا'), ('C3', 'stationery', 'حقائب')])
    {'id': c.$1, 'type': c.$2, 'name': c.$3, 'status': 'active', 'sort_order': 1},
];
final subcategories = [
  {'id': 'S1', 'parent_category_id': 'C1', 'name': 'دفاتر', 'status': 'active', 'sort_order': 1},
  {'id': 'S2', 'parent_category_id': 'C1', 'name': 'أقلام', 'status': 'active', 'sort_order': 2},
];
final banners = [
  {'id': 'B1', 'title': 'خصم ١٠٪ على الملازم', 'subtitle': 'لفترة محدودة', 'active': true,
   'status': 'active', 'placement': 'home', 'sort_order': 1, 'image_path': null},
];
final booklets = [
  for (final b in [
    ('ملزمة الثالث وزاريات', 'published', 'الرياضيات', 'السادس الإعدادي', 7000),
    ('ملزمة السادس الفصل الثالث', 'published', 'الرياضيات', 'السادس الإعدادي', 3500),
    ('ملزمة التكامل', 'review', 'الرياضيات', 'الثالث المهني', 5000),
    ('ملزمة الفيزياء', 'hidden', 'الفيزياء', 'الخامس العلمي', 6000),
  ])
    {'id': 'K${b.$1.hashCode}', 'title': b.$1, 'teacher_id': 'T1', 'subject': b.$3,
     'grade': b.$4, 'price': b.$5, 'status': b.$2, 'cover_path': '',
     'created_at': '2026-12-20T10:00:00Z', 'deleted_at': null},
];
final books = [
  {'id': 'BK1', 'name': 'كتاب الرياضيات السادس', 'title': 'كتاب الرياضيات السادس', 'type': 'book',
   'price': 9000, 'stock': 25, 'status': 'published', 'created_at': '2026-12-20T10:00:00Z'},
];
final accounts = [
  {'id': 'T1', 'role': 'teacher', 'name': 'أ. مصطفى نعمت', 'status': 'active', 'deleted_at': null},
  {'id': 'L1', 'role': 'library', 'name': 'مكتبة النور', 'status': 'active', 'deleted_at': null},
];

http.Client mock() => MockClient((request) async {
  final path = request.url.path;
  Object body = [];
  if (path.endsWith('/products')) {
    body = request.url.query.contains('book') ? books : products;
  } else if (path.endsWith('/categories')) {
    body = categories;
  } else if (path.endsWith('/product_subcategories')) {
    body = subcategories;
  } else if (path.endsWith('/banners')) {
    body = banners;
  } else if (path.endsWith('/booklets')) {
    body = booklets;
  } else if (path.endsWith('/teacher_courses')) {
    body = [
      for (final c in [('دورة التفاضل والتكامل', 'published'), ('مراجعة وزاري الرياضيات', 'pending'), ('دورة الفيزياء', 'hidden')])
        {'id': 'TC${c.$1.hashCode}', 'title': c.$1, 'status': c.$2, 'teacher_id': 'T1', 'price': 25000, 'created_at': '2026-12-20T10:00:00Z'},
    ];
  } else if (path.endsWith('/teacher_courses_settings')) {
    body = [];
  } else if (path.endsWith('/rpc/alin_admin_finance_overview_v2')) {
    body = {'ok': true, 'platform_profit': 412500, 'teacher_remaining': 27762, 'collector_remaining': 185000, 'book_supplier_pending': 9000};
  } else if (path.contains('/rpc/')) {
    body = [];
  } else if (path.endsWith('/accounts')) {
    body = request.url.query.contains('teacher') ? accounts.take(1).toList() : accounts;
  }
  return http.Response(jsonEncode(body), 200,
      request: request, headers: {'content-type': 'application/json; charset=utf-8'});
});

Future<void> loadFonts() async {
  final dir = Platform.environment['SHOT_FONT_DIR'] ?? '/tmp/fonts';
  for (final family in ['Roboto', 'FlutterTest', 'Ahem']) {
    final loader = FontLoader(family);
    for (final f in ['Cairo-Regular.ttf']) {
      final file = File('$dir/$f');
      if (file.existsSync()) {
        loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
      }
    }
    await loader.load();
  }
  final root = Platform.environment['FLUTTER_ROOT'] ?? '';
  final icons = File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (icons.existsSync()) {
    final l = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
    await l.load();
  }
}

ThemeData shotTheme() {
  // Button and chip styles set their own TextStyle without a family; in tests
  // that falls back to the box font, so name the loaded family explicitly.
  final base = BusinessBrand.theme();
  const family = TextStyle(fontFamily: 'Roboto', fontWeight: FontWeight.w800);
  return base.copyWith(
    filledButtonTheme: FilledButtonThemeData(
      style: base.filledButtonTheme.style!.copyWith(textStyle: const WidgetStatePropertyAll(family)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: base.outlinedButtonTheme.style!.copyWith(textStyle: const WidgetStatePropertyAll(family)),
    ),
    chipTheme: base.chipTheme.copyWith(labelStyle: base.chipTheme.labelStyle!.copyWith(fontFamily: 'Roboto')),
  );
}

Widget app(Widget child) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: shotTheme(),
  locale: const Locale('ar'),
  supportedLocales: const [Locale('ar')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: child,
);

void main() {
  setUpAll(loadFonts);
  final repo = BusinessRepository(SupabaseClient('http://localhost', 'k',
      httpClient: mock(), authOptions: const AuthClientOptions(autoRefreshToken: false)));
  final desk = Platform.environment['SHOT_DESK'] == '1';
  final tag = desk ? 'desk' : 'mob';

  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() async {
      for (var i = 0; i < 8; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
      }
    });
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> shoot(WidgetTester tester, String name, Widget page) async {
    tester.view.physicalSize = desk ? const Size(1366, 820) * 1.5 : const Size(390, 844) * 3;
    tester.view.devicePixelRatio = desk ? 1.5 : 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(page));
    await settle(tester);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/${name}_$tag.png'));
  }

  testWidgets('summary', (t) {
    final parties = BusinessFinanceParties.fromAccounts(money.accounts);
    return shoot(t, 'summary', Scaffold(body: AdminFinanceView(
      overview: const {'platform_profit': 412500, 'collector_remaining': 185000, 'teacher_remaining': 27762, 'book_supplier_pending': 9000},
      toYou: BusinessFinanceParties.open(parties, money.balances, MoneyDirection.toYou),
      byYou: BusinessFinanceParties.open(parties, money.balances, MoneyDirection.byYou),
      suppliers: const [{'supplier_key': 'printer:P1', 'supplier_name': 'مطبعة الرافدين', 'pending_amount': 9000, 'orders_count': 3}],
      balancesLoading: false, balancesMissing: 0, receipts: const [],
      receiptParty: (_) => '', busyKey: null,
      onSettle: (_) {}, onSettleSupplier: (_) {}, onOpenStatement: (_) {},
      onOpenReceipts: () {}, onOpenDetails: () {}, onRetryBalances: () {},
    )));
  });
  testWidgets('advanced', (t) => shoot(t, 'advanced', AdminFinanceV2Screen(repository: repo)));
  testWidgets('statement', (t) => shoot(t, 'statement', AdminPartyStatementScreen(
    repository: repo,
    account: const {'id': 'T1', 'role': 'teacher', 'name': 'أ. مصطفى نعمت'},
    debugLoader: () async => [
      {'ok': true, 'earned': 101762, 'settled': 74000, 'remaining': 27762, 'debt_total': 0, 'party_name': 'أ. مصطفى نعمت', 'orders_count': 57, 'settlements': [
        {'id': 'S1', 'amount': 32000, 'status': 'paid', 'created_at': '2026-12-26T11:16:52Z', 'payment_method': 'cash', 'receipt_number': 'RC-261226111652-ec252'}]},
      [for (var i = 0; i < 6; i++) {'id': 'L$i', 'order_id': 'O$i', 'order_number': 'AL-10$i', 'title': 'ملزمة الثالث وزاريات', 'student_name': 'علي حسين', 'total': 9000, 'teacher': 1785, 'teacher_id': 'T1', 'status': 'completed', 'created_at': '2026-12-2${i}T10:00:00Z'}],
    ],
  )));
}
