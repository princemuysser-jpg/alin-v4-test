@Tags(['shots'])
library;

import 'dart:io';

import 'package:alin_flutter/core/alin_theme.dart';
import 'package:alin_flutter/core/app_scope.dart';
import 'package:alin_flutter/core/device_store.dart';
import 'package:alin_flutter/data/alin_repository.dart';
import 'package:alin_flutter/models/catalog.dart';
import 'package:alin_flutter/screens/details_screen.dart';
import 'package:alin_flutter/screens/cart_screen.dart';
import 'package:alin_flutter/state/app_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> loadFonts() async {
  final file = File('${Platform.environment['SHOT_FONT_DIR'] ?? '/tmp/fonts'}/Cairo-Regular.ttf');
  for (final family in ['Roboto', 'FlutterTest', 'Ahem', 'Almarai_regular', 'Almarai_700', 'Almarai_800']) {
    if (!file.existsSync()) break;
    final l = FontLoader(family)..addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
    await l.load();
  }
  final icons = File('${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (icons.existsSync()) {
    await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())))).load();
  }
}

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await loadFonts();
  });
  final desk = Platform.environment['SHOT_DESK'] == '1';
  final tag = desk ? 'desk' : 'mob';

  Future<AppController> controller() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final c = AppController(
      repository: AlinRepository(SupabaseClient('http://localhost', 'k', authOptions: const AuthClientOptions(autoRefreshToken: false))),
      store: DeviceStore(prefs),
    );
    c.bootstrap = BootstrapData.fromMap({
      'categories': [
        {'id': 'CAT-BOOKLETS', 'name': 'ملازم', 'type': 'booklet', 'sort_order': 1},
        {'id': 'C2', 'name': 'قرطاسية', 'type': 'stationery', 'sort_order': 2},
      ],
      'products': [
        for (final p in [('دفتر سلك', 2500), ('قلم جاف', 500), ('حقيبة', 22000)])
          {'id': 'P${p.$1}', 'name': p.$1, 'type': 'stationery', 'price': p.$2, 'stock': 20, 'status': 'published'},
      ],
    });
    return c;
  }

  Widget app(AppController c, Widget child) => AppScope(
    controller: c,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AlinTheme.light(),
      locale: const Locale('ar', 'IQ'),
      supportedLocales: const [Locale('ar', 'IQ')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(body: SafeArea(child: child)),
    ),
  );

  void size(WidgetTester t) {
    t.view.physicalSize = desk ? const Size(1366, 900) * 1.5 : const Size(390, 1150) * 3;
    t.view.devicePixelRatio = desk ? 1.5 : 3;
    addTearDown(t.view.reset);
  }

  testWidgets('set choice and cart rules', (t) async {
    size(t);
    final c = await controller();
    final item = StoreItem.product({'id': 'N', 'name': 'دفتر سلك ١٠٠ ورقة', 'type': 'stationery', 'category': 'دفاتر', 'price': 500, 'pack_price': 4000, 'pack_size': 12, 'stock': 40, 'description': 'دفتر ورق أبيض للمدرسة'}, const []);
    final book = StoreItem.product({'id': 'B', 'name': 'كتاب', 'type': 'book', 'price': 3000, 'stock': 5}, const []);
    await t.pumpWidget(app(c, DetailsScreen(item: item)));
    await t.pump(const Duration(milliseconds: 400));
    final pack = find.textContaining('سيت 12');
    await t.ensureVisible(pack);
    await t.tap(pack);
    await t.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/x_store_$tag.png'));
    c.bootstrap!.settings['min_product_order'] = '7000';
    c.cart.add(CartItem(item: item, purchaseType: 'pack'));
    expect(c.productOrderShortfall, 3000);
    c.cart.add(CartItem(item: book));
    expect(c.productOrderShortfall, 0);
  });
}
