// Renders the "store & content" admin pages with sample data into PNGs.
// Run with: flutter test --update-goldens test/content_shots_test.dart
@Tags(['shots'])
library;

import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';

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
import 'package:alin_business/screens/library_dashboard_screen.dart';
import 'package:alin_business/screens/supplier_dashboard_screen.dart';
import 'package:alin_business/screens/admin_dashboard_screen.dart';
import 'package:alin_business/screens/supplier_statement_screen.dart';
import 'package:alin_business/core/supplier_statement_pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:alin_business/screens/admin_suppliers_screen.dart';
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
  for (final c in [('C1', 'stationery', 'قرطاسية'), ('C2', 'gift', 'هدايا'), ('CAT-BOOKS', 'stationery', 'كتب')])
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

bool libraryMode = false;
bool shopClosed = true;

final stmt = {
  'ok': true, 'opening': 42000, 'earned': 198800, 'settled': 120000, 'closing': 120800, 'sales_count': 52, 'truncated': false,
  'rows': [for (var i = 0; i < 52; i++) {'id': 'L$i', 'order_number': 'AL-2612${(i ~/ 2 + 1).toString().padLeft(2, '0')}-0$i', 'title': i.isEven ? 'دفتر سلك A4 ١٠٠ ورقة (سيت 12 قطعة)' : 'مظللات ستابيلو ٦ ألوان', 'qty': i.isEven ? 1 : 2, 'pack_size': i.isEven ? 12 : null, 'merchandise_total': 5000, 'amount': 3500, 'status': 'pending', 'created_at': '2026-12-${(i ~/ 2 + 1).toString().padLeft(2, '0')}T10:00:00Z'}],
  'settlements': [{'id': 'X', 'amount': 120000, 'orders_count': 25, 'note': 'نقدي', 'created_at': '2026-12-20T10:00:00Z'}],
};

List<Map<String, dynamic>> iconRows = [];
final writes = <String>[];

class FakePicker extends FilePicker {
  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle, String? initialDirectory, FileType type = FileType.any, List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading, bool? allowCompression, int compressionQuality = 0, bool allowMultiple = false,
    bool withData = false, bool withReadStream = false, bool lockParentWindow = false, bool readSequential = false,
  }) async {
    final b = File('test/assets/cart.png').readAsBytesSync();
    return FilePickerResult([PlatformFile(name: 'cart.png', size: b.length, bytes: b)]);
  }
}

http.Client mock() => MockClient((request) async {
  final path = request.url.path;
  Object body = [];
  if (request.method != 'GET') writes.add('${request.method} ${request.url} ${request.bodyBytes.length} ${path.contains('storage') ? '' : request.body}');
  if (path.contains('/storage/')) {
    return http.Response(jsonEncode({'Key': 'k', 'Id': '1'}), 200, request: request, headers: {'content-type': 'application/json'});
  }
  if (path.endsWith('/settings')) {
    return http.Response(jsonEncode(iconRows), 200, request: request, headers: {'content-type': 'application/json; charset=utf-8'});
  }
  if (path.endsWith('/rpc/alin_supplier_closures')) {
    body = shopClosed ? [{'supplier_id': 'S1', 'name': 'مكتبة الأمل', 'reopen_on': '2026-12-30', 'note': 'جرد سنوي'}] : [];
  } else if (path.endsWith('/rpc/alin_supplier_proposals')) {
    body = [
      {'id': 'SPP1', 'name': 'مقلمة قماش بسحّاب', 'type': 'stationery', 'price': 6000, 'stock': 15, 'images': [], 'status': 'pending', 'created_at': '2026-12-28T08:00:00Z'},
      {'id': 'SPP2', 'name': 'علبة هدايا كبيرة', 'type': 'gift', 'price': 18000, 'stock': 4, 'images': [], 'status': 'rejected', 'admin_note': 'السعر عالي، إذا يصير 14 ألف نقبلها', 'created_at': '2026-12-26T08:00:00Z'},
      {'id': 'SPP3', 'name': 'أقلام رصاص علبة', 'type': 'stationery', 'price': 3000, 'stock': 30, 'images': [], 'status': 'approved', 'created_at': '2026-12-24T08:00:00Z'},
    ];
  } else if (path.endsWith('/rpc/alin_admin_supplier_proposals')) {
    body = [
      {'id': 'SPP1', 'supplier_id': 'S1', 'supplier_name': 'مكتبة الأمل', 'name': 'مقلمة قماش بسحّاب', 'type': 'stationery', 'price': 6000, 'stock': 15, 'images': [], 'description': 'قماش سميك، ثلاث ألوان: أسود وأزرق ووردي', 'last_share_percent': 70, 'created_at': '2026-12-28T08:00:00Z'},
      {'id': 'SPP4', 'supplier_id': 'S1', 'supplier_name': 'مكتبة الأمل', 'name': 'دفتر ٦٠ ورقة', 'type': 'stationery', 'price': 500, 'pack_size': 12, 'pack_price': 4000, 'stock': 60, 'images': [], 'last_share_percent': 70, 'created_at': '2026-12-28T09:00:00Z'},
    ];
  } else if (path.endsWith('/rpc/alin_supplier_statement')) {
    body = stmt;
  } else if (path.endsWith('/rpc/alin_supplier_order_info')) {
    body = [
      for (final (i, st) in const [(0, 'unavailable'), (1, 'ready'), (2, null)])
        {'order_id': 'O$i', 'title': i.isEven ? 'مظللات ستابيلو ٦ ألوان' : 'دفتر سلك A4', 'supplier_id': 'S1', 'name': 'مكتبة الأمل',
         'phone': '07701112222', 'area': 'شارع المتنبي', 'landmark': 'مقابل مقهى الشابندر', 'reopen_on': i == 2 ? '2026-12-30' : null, 'supplier_status': st, 'supplier_note': i == 0 ? 'عندي لون ثاني' : null},
    ];
  } else if (path.endsWith('/rpc/alin_supplier_summary')) {
    body = {
      'ok': true, 'supplier_id': 'S1', 'supplier_name': 'مكتبة الأمل', 'pending': 48600, 'settled': 120000,
      'sold_count': 37, 'sales_total': 230000,
      'open_orders': [
        {'id': 'O1', 'order_number': 'AL-261228-01-aa11', 'title': 'دفتر سلك A4 ١٠٠ ورقة', 'qty': 3, 'status': 'assigned', 'created_at': '2026-12-28T08:00:00Z', 'courier_name': 'حيدر علي'},
        {'id': 'O2', 'supplier_status': 'unavailable', 'supplier_note': 'عندي لون ثاني', 'order_number': 'AL-261228-02-bb22', 'title': 'مظللات ستابيلو ٦ ألوان', 'qty': 1, 'status': 'new', 'created_at': '2026-12-28T09:00:00Z', 'product_variant_name': 'باستيل'},
        {'id': 'O5', 'order_number': 'AL-261228-05-ee55', 'title': 'لاصق شفاف عريض', 'qty': 2, 'status': 'accepted', 'supplier_status': 'ready', 'created_at': '2026-12-28T07:30:00Z', 'courier_name': 'محمد علي'},
        {'id': 'O4', 'order_number': 'AL-261228-04-dd44', 'title': 'دفتر رسم كبير', 'qty': 4, 'status': 'new', 'created_at': '2026-12-28T09:30:00Z'},
        {'id': 'O3', 'order_number': 'AL-261228-03-cc33', 'title': 'أقلام جاف أزرق', 'qty': 10, 'status': 'picked_up', 'created_at': '2026-12-28T07:00:00Z', 'courier_name': 'محمد أحمد'},
      ],
      'rows': [
        for (var i = 0; i < 6; i++) {'id': 'L$i', 'order_number': 'AL-2612$i', 'title': i.isEven ? 'دفتر سلك A4' : 'مظللات ستابيلو', 'qty': 2, 'amount': 2800, 'status': i < 3 ? 'pending' : 'settled', 'created_at': '2026-12-2${i}T10:00:00Z'},
      ],
      'settlements': [{'id': 'SPS1', 'amount': 120000, 'orders_count': 25, 'created_at': '2026-12-20T10:00:00Z'}],
      'products': [
        {'id': 'P1', 'name': 'دفتر سلك A4 ١٠٠ ورقة', 'price': 2000, 'stock': 24, 'low_stock_limit': 5, 'supplier_share_percent': 70},
        {'id': 'P2', 'name': 'مظللات ستابيلو ٦ ألوان', 'price': 6000, 'sale_price': 5500, 'stock': 3, 'low_stock_limit': 5, 'supplier_share_percent': 75},
        {'id': 'P3', 'name': 'أقلام جاف أزرق (علبة)', 'price': 4000, 'stock': 0, 'low_stock_limit': 3, 'supplier_share_percent': 70},
      ],
    };
  } else if (path.endsWith('/rpc/alin_admin_supplier_balances')) {
    body = [
      {'id': 'S1', 'name': 'مكتبة الأمل', 'pending': 48600, 'settled': 120000, 'sold_count': 37, 'pending_count': 12, 'products_count': 14},
      {'id': 'S2', 'name': 'قرطاسية النور', 'pending': 0, 'settled': 30000, 'sold_count': 9, 'pending_count': 0, 'products_count': 6},
    ];
  } else if (path.endsWith('/orders') && libraryMode) {
    final now = DateTime.now().toUtc().toIso8601String();
    const st = ['new', 'new', 'processing', 'printing', 'ready', 'ready', 'completed', 'completed'];
    body = [for (var i = 0; i < st.length; i++) {
      'id': 'L$i', 'order_number': 'AL-30$i', 'title': i.isEven ? 'ملزمة الثالث وزاريات' : 'ملزمة السادس الفصل الثاني',
      'kind': 'booklet', 'status': st[i], 'student_name': ['علي حسين', 'زهراء كريم', 'محمد جاسم', 'نور الهدى'][i % 4],
      'student_phone': '0770123456$i', 'qty': i == 0 ? 3 : 1, 'unit_price': 7000, 'total': 7000, 'delivery_fee': 0,
      'fulfillment_type': 'pickup', 'library_id': 'L1', 'library_profit': 700, 'payment_status': 'cod_pending',
      'created_at': '2026-12-2${i}T10:00:00Z', 'updated_at': i == 4 ? DateTime.now().subtract(const Duration(days: 3)).toUtc().toIso8601String() : now, 'delivered_at': i >= 6 ? now : null}];
  } else if (path.endsWith('/accounts') && libraryMode) {
    final one = {'id': 'L1', 'name': 'مكتبة النور', 'phone': '0770', 'area': 'الكرادة', 'is_open': true, 'open_status': 'open', 'status': 'active'};
    body = (request.headers['Accept'] ?? '').contains('object') ? one : [one];
  } else if (path.endsWith('/settlements') && libraryMode) {
    body = [{'id': 'S1', 'receipt_number': 'RC-261227-01', 'party_role': 'library', 'party_id': 'L1', 'amount': 35000, 'payment_method': 'cash', 'status': 'received', 'created_at': '2026-12-20T10:00:00Z'}];
  } else if (path.endsWith('/orders')) {
    final now = DateTime.now().toUtc().toIso8601String();
    const st = ['assigned', 'assigned', 'accepted', 'out_for_delivery', 'delivered', 'delivered', 'delivered', 'completed'];
    body = [for (var i = 0; i < st.length; i++) {
      'id': 'O$i', 'order_number': 'AL-20$i', 'title': i.isEven ? 'ملزمة الثالث وزاريات' : 'دفتر سلك A4',
      'kind': 'stationery', 'pickup_source_type': 'supplier', 'status': st[i], 'student_name': ['علي حسين', 'زهراء كريم', 'محمد جاسم', 'نور الهدى'][i % 4],
      'student_phone': '0770123456$i', 'qty': i == 0 ? 3 : 1, 'unit_price': 7000, 'total': 9000, 'delivery_fee': 2000,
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
    body = [for (var i = 0; i < 8; i++) {'id': 'O$i', 'order_number': 'AL-10$i', 'title': i.isEven ? 'ملزمة الثالث وزاريات' : 'ملزمة السادس الفصل الثالث', 'kind': 'booklet', 'qty': i == 0 ? 3 : 1, 'unit_price': 7000, 'total': 9000, 'status': i < 6 ? 'completed' : 'pending', 'teacher_profit': 1785, 'created_at': '2026-12-2${i}T10:00:00Z', 'teacher_id': 'T1', 'student_name': 'علي حسين'}];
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
    body = [for (var i = 0; i < 8; i++) {'id': 'O$i', 'order_number': 'AL-10$i', 'title': i.isEven ? 'ملزمة الثالث وزاريات' : 'ملزمة السادس الفصل الثالث', 'kind': 'booklet', 'qty': i == 0 ? 3 : 1, 'unit_price': 7000, 'total': 9000, 'status': i < 6 ? 'completed' : 'pending', 'teacher_profit': 1785, 'created_at': '2026-12-2${i}T10:00:00Z', 'teacher_id': 'T1', 'student_name': 'علي حسين'}];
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
    body = request.url.query.contains('supplier') ? [{'id': 'S1', 'name': 'مكتبة الأمل', 'status': 'active'}] : request.url.query.contains('teacher') ? accounts.take(1).toList() : accounts;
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
  const sup = BusinessAccount(id: 'S1', role: 'supplier', name: 'مكتبة الأمل', username: 's', status: 'active', authUserId: 'u');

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

  Future<void> shot(String n) => expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/${n}_$tag.png'));

  testWidgets('banners', (t) async {
    size(t);
    HttpOverrides.global = null;
    late HttpServer server;
    await t.runAsync(() async {
      server = await HttpServer.bind('127.0.0.1', 0);
      server.listen((r) async {
        r.response.headers.contentType = ContentType('image', 'png');
        r.response.add(File('test/assets/banner.png').readAsBytesSync());
        await r.response.close();
      });
    });
    final img = 'http://127.0.0.1:${server.port}/b.png';
    banners.clear();
    banners.addAll([
      {'id': 'B1', 'title': 'احصل على خصومات توصل بسعر الجمله', 'subtitle': '', 'active': true, 'status': 'active', 'placement': 'store', 'sort_order': 1, 'image_path': img, 'starts_at': '2026-08-15T00:00:00+00:00', 'ends_at': '2026-09-01T00:00:00+00:00'},
      {'id': 'B2', 'title': 'كل شي يسهلك ويا منصة الين', 'subtitle': '', 'active': true, 'status': 'active', 'placement': 'store', 'sort_order': 1, 'image_path': img, 'starts_at': null, 'ends_at': null},
    ]);
    await t.pumpWidget(app(AdminStoreManagementScreen(repository: repo, initialTab: StoreManagementTab.banners)));
    await settle(t); await settle(t);
    await shot('b_list');
    await t.tap(find.text('شغّله من جديد'));
    await settle(t);
    await shot('b_restart');
    await t.tap(find.byKey(const ValueKey('banner-end')));
    await settle(t);
    await shot('b_picker');
    await t.tap(find.text('إلغاء').last);
    await settle(t);
    await t.tap(find.text('شهر'));
    await settle(t);
    await t.tap(find.text('شغّل الإعلان'));
    await settle(t); await settle(t);
    print('@@LOG ${writes.join(' || ')}');
    await shot('b_after');
    await t.tap(find.byType(PopupMenuButton<String>).first);
    await settle(t);
    await t.tap(find.text('تعديل').last);
    await settle(t); await settle(t);
    await shot('b_edit');
    await t.drag(find.byType(SingleChildScrollView).last, const Offset(0, -600));
    await settle(t);
    await shot('b_edit2');
    await t.runAsync(() => server.close(force: true));
  });
}
