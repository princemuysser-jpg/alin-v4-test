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
import 'package:alin_business/models/business_account.dart';
import 'package:alin_business/screens/admin_teacher_courses_screen.dart';
import 'package:alin_business/screens/teacher_courses_screen.dart';
import 'package:alin_business/screens/teacher_dashboard_screen.dart';
import 'package:alin_business/screens/courier_dashboard_screen.dart';
import 'package:alin_business/screens/admin_courier_hub_screen.dart';
import 'package:alin_business/screens/admin_coupons_screen.dart';
import 'package:alin_business/screens/admin_tools_screen.dart';
import 'package:alin_business/widgets/admin_home_view.dart';
import 'package:alin_business/widgets/admin_orders_view.dart';
import 'package:alin_business/widgets/admin_accounts_view.dart';
import 'package:alin_business/widgets/business_role_navigation.dart';
import 'package:alin_business/widgets/content_identity.dart';
import 'package:alin_business/screens/teacher_publishing_screen.dart';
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
  if (path.endsWith('/orders')) {
    final now = DateTime.now().toUtc().toIso8601String();
    const st = ['assigned', 'assigned', 'accepted', 'out_for_delivery', 'delivered', 'delivered', 'delivered', 'completed'];
    body = [for (var i = 0; i < st.length; i++) {
      'id': 'O$i', 'order_number': 'AL-20$i', 'title': i.isEven ? 'ملزمة الثالث وزاريات' : 'دفتر سلك A4',
      'kind': 'booklet', 'status': st[i], 'student_name': ['علي حسين', 'زهراء كريم', 'محمد جاسم', 'نور الهدى'][i % 4],
      'student_phone': '0770123456$i', 'qty': 1, 'unit_price': 7000, 'total': 9000, 'delivery_fee': 2000,
      'courier_fee': 2000, 'delivery_area': i.isEven ? 'الكرادة' : 'المنصور', 'delivery_landmark': 'قرب جامع الرحمن',
      'checkout_group_id': 'G$i', 'created_at': '2026-12-2${i}T10:00:00Z', 'updated_at': now,
      'delivered_at': i >= 4 ? (i < 6 ? now : '2026-12-20T10:00:00Z') : null, 'courier_id': 'C1'}];
  } else if (path.endsWith('/rpc/alin_courier_profile')) {
    body = {'ok': true, 'courier': {'availability': 'available', 'area': 'الكرادة', 'areas': ['الكرادة', 'المنصور']}};
  } else if (path.endsWith('/products')) {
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
  } else if (path.endsWith('/alin_teacher_orders')) {
    body = [for (var i = 0; i < 8; i++) {'id': 'O$i', 'order_number': 'AL-10$i', 'title': i.isEven ? 'ملزمة الثالث وزاريات' : 'ملزمة السادس الفصل الثالث', 'kind': 'booklet', 'qty': 1, 'unit_price': 7000, 'total': 9000, 'status': i < 6 ? 'completed' : 'pending', 'teacher_profit': 1785, 'created_at': '2026-12-2${i}T10:00:00Z', 'teacher_id': 'T1', 'student_name': 'علي حسين'}];
  } else if (path.endsWith('/teacher_settlements')) {
    body = [{'id': 'S1', 'receipt_number': 'RC-261226111652-ec252', 'teacher_id': 'T1', 'amount': 7000, 'payment_method': 'cash', 'status': 'paid', 'created_at': '2026-12-20T10:00:00Z'}];
  } else if (path.endsWith('/rpc/alin_finance_party_summary_v2')) {
    body = {'ok': true, 'remaining': 3710, 'earned': 10710, 'settled': 7000};
  } else if (path.endsWith('/teacher_courses_settings')) {
    body = [];
  } else if (path.endsWith('/teacher_courses')) {
    body = [
      {'id': 'TC1', 'title': 'دورة مراجعة وزاري الرياضيات', 'teacher_id': 'T1', 'teacher_name': 'أ. مصطفى نعمت', 'subject': 'الرياضيات', 'grade': 'السادس الإعدادي', 'start_date': '2027-01-10', 'mode': 'حضوري', 'price': 25000, 'status': 'published', 'created_at': '2026-12-20T10:00:00Z'},
      {'id': 'TC2', 'title': 'دورة التكامل', 'teacher_id': 'T1', 'teacher_name': 'أ. مصطفى نعمت', 'subject': 'الرياضيات', 'grade': 'الثالث المهني', 'start_date': '2027-01-15', 'mode': 'أونلاين', 'price': 15000, 'status': 'pending', 'created_at': '2026-12-21T10:00:00Z'},
    ];
  } else if (path.endsWith('/alin_teacher_orders')) {
    body = [for (var i = 0; i < 8; i++) {'id': 'O$i', 'order_number': 'AL-10$i', 'title': i.isEven ? 'ملزمة الثالث وزاريات' : 'ملزمة السادس الفصل الثالث', 'kind': 'booklet', 'qty': 1, 'unit_price': 7000, 'total': 9000, 'status': i < 6 ? 'completed' : 'pending', 'teacher_profit': 1785, 'created_at': '2026-12-2${i}T10:00:00Z', 'teacher_id': 'T1', 'student_name': 'علي حسين'}];
  } else if (path.endsWith('/teacher_settlements')) {
    body = [{'id': 'S1', 'receipt_number': 'RC-261226111652-ec252', 'teacher_id': 'T1', 'amount': 7000, 'payment_method': 'cash', 'status': 'paid', 'created_at': '2026-12-20T10:00:00Z'}];
  } else if (path.endsWith('/rpc/alin_finance_party_summary_v2')) {
    body = {'ok': true, 'remaining': 3710, 'earned': 10710, 'settled': 7000};
  } else if (path.endsWith('/teacher_courses_settings')) {
    body = [{'id': 'main', 'section_visible': true}];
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
  const admin = BusinessAccount(id: 'A1', role: 'admin', name: 'معيسر صلاح', username: 'a', status: 'active', authUserId: 'u');

  Map<String, dynamic> order(int i, String status) => {
    'id': 'O$i', 'order_number': 'AL-2612${i}0', 'student_name': ['علي حسين', 'زهراء كريم', 'محمد جاسم', 'نور الهدى'][i % 4],
    'student_phone': '07701234567', 'title': 'ملزمة الثالث وزاريات', 'qty': 1, 'total': 9000 + i * 1000,
    'delivery_fee': 2000, 'courier_fee': 1500, 'platform_profit': 1500, 'fulfillment_type': 'home_delivery',
    'delivery_area': i.isEven ? 'الكرادة' : 'المنصور', 'delivery_landmark': 'قرب جامع الرحمن', 'courier_id': i > 2 ? 'C1' : '',
    'status': status, 'created_at': '2026-12-2${i}T09:00:00Z', '_checkout_key': 'group:$i',
  };
  final orders = [order(1, 'new'), order(2, 'printing'), order(3, 'ready'), order(4, 'out_for_delivery'), order(5, 'completed'), order(6, 'new')];

  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() async {
      for (var i = 0; i < 8; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
      }
    });
    await tester.pump(const Duration(milliseconds: 600));
  }

  void size(WidgetTester t) {
    t.view.physicalSize = desk ? const Size(1366, 860) * 1.5 : const Size(390, 900) * 3;
    t.view.devicePixelRatio = desk ? 1.5 : 3;
    addTearDown(t.view.reset);
  }

  Widget shell(int section, Widget view) => Builder(builder: (context) {
    final themed = Theme(
      data: ContentIdentity.of(const [ContentSection.adminHome, ContentSection.orders, ContentSection.accounts][section == 2 ? 2 : section]).theme(Theme.of(context)),
      child: view,
    );
    if (!desk) return Scaffold(body: themed);
    return Scaffold(body: Row(children: [
      AdminDesktopNavigationSidebar(repository: repo, account: admin, selectedSection: section, onSectionChanged: (_) {}, onLogout: () async {}),
      Expanded(child: themed),
    ]));
  });

  testWidgets('admin home', (t) async {
    size(t);
    await t.pumpWidget(app(shell(0, AdminHomeView(
      now: DateTime(2026, 12, 27, 12),
      tasks: [AdminHomeTask(icon: Icons.schedule_rounded, accent: Colors.orange, title: '2 طلبات جاهزة وما انستلمت', detail: 'صارلها يومين بدون حركة', action: 'شوفها', onTap: () {})],
      groupedOrders: orders, weekProfit: 88200,
      salesByDay: const [42000, 0, 56000, 35500, 63000, 49000, 21000], totalSales: 1234000,
      owedToPlatform: 145000, owedByPlatform: 62000,
      onOpenOrders: (_) {}, onOpenOrder: (_) {}, onOpenFinance: () {}, statusLabel: (s) => s,
    ))));
    await settle(t);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/a_0_$tag.png'));
  });

  testWidgets('admin orders', (t) async {
    size(t);
    final c = TextEditingController();
    await t.pumpWidget(app(shell(1, AdminOrdersView(
      orders: orders, openCount: 5, countFor: (f) => f == 'all' ? 6 : f == 'new' ? 2 : f == 'done' ? 1 : 5,
      filter: 'active', dateFilter: 'all', sort: 'newest', cancelReason: 'all', cancelReasons: const [],
      searchController: c, selectedKey: null, busy: false, statusLabel: (s) => s, placeOf: (o) => '${o['delivery_area']}',
      onFilter: (_) {}, onSearch: (_) {}, onDate: (_) {}, onSort: (_) {}, onCancelReason: (_) {}, onReceipts: () {}, onClear: () {},
      onSelect: (o, {required wide}) {}, onStep: (o, s) {}, panelBuilder: (o) => Text('${o['student_name']}'),
    ))));
    await settle(t);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/a_1_$tag.png'));
  });

  testWidgets('admin accounts', (t) async {
    size(t);
    await t.pumpWidget(app(shell(2, AdminAccountsView(
      accounts: [
        for (final (i, r) in const ['teacher', 'library', 'courier', 'printer', 'teacher', 'admin'].indexed)
          {'id': 'X$i', 'role': r, 'name': ['أ. مصطفى نعمت', 'مكتبة النور', 'حيدر علي', 'مطبعة الرافدين', 'أ. سارة كاظم', 'معيسر'][i], 'status': i == 4 ? 'pending' : 'active', 'phone': '0770000000$i', 'username': 'u$i'},
      ],
      balances: const {}, balancesLoading: false, onCreate: () {}, onEdit: (_) {}, onOpenStatement: (_) {},
    ))));
    await settle(t);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/a_2_$tag.png'));
  });

  for (final (i, screen) in [
    AdminCourierHubScreen(repository: repo),
    AdminCouponsScreen(repository: repo),
    AdminToolsScreen(repository: repo, canBackup: true),
  ].indexed) {
    testWidgets('admin screen $i', (t) async {
      size(t);
      await t.pumpWidget(app(screen));
      await settle(t);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/a_s${i}_$tag.png'));
    });
  }

  if (!desk) {
    testWidgets('admin drawer', (t) async {
      size(t);
      await t.pumpWidget(app(Scaffold(
        drawer: BusinessRoleNavigationDrawer(repository: repo, account: admin, onLogout: () async {}, adminSection: 1, onAdminSectionChanged: (_) {}),
        body: const SizedBox(),
      )));
      final state = t.firstState<ScaffoldState>(find.byType(Scaffold));
      state.openDrawer();
      await settle(t);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/a_d_$tag.png'));
    });
  }
}
