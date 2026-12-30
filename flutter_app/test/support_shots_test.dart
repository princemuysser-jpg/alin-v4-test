@Tags(['shots'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:alin_flutter/core/alin_theme.dart';
import 'package:alin_flutter/core/app_scope.dart';
import 'package:alin_flutter/core/device_store.dart';
import 'package:alin_flutter/data/alin_repository.dart';
import 'package:alin_flutter/models/catalog.dart';
import 'package:alin_flutter/screens/home_shell.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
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
      repository: AlinRepository(SupabaseClient('http://localhost', 'k', httpClient: MockClient((r) async {
        final body = r.url.path.endsWith('alin_student_orders')
            ? [
                {'order_number': 'AL-261230101500-01-a1b2', 'item_name': 'ملزمة السادس الفصل الثالث', 'status': 'out_for_delivery', 'created_at': '2026-12-30'},
                {'order_number': 'AL-261229181000-01-c3d4', 'item_name': 'دفتر سلك (سيت 12 قطعة)', 'status': 'new', 'created_at': '2026-12-29'},
              ]
            : [];
        return http.Response.bytes(utf8.encode(jsonEncode(body)), 200, headers: {'content-type': 'application/json; charset=utf-8'}, request: r);
      }), authOptions: const AuthClientOptions(autoRefreshToken: false))),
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

  for (final dark in [false, true]) {
    testWidgets('support dark=$dark', (t) async {
      size(t);
      t.view.physicalSize = desk ? const Size(1366, 900) * 1.5 : const Size(390, 844) * 3;
      final c = await controller();
      c.bootstrap!.settings['whatsapp'] = 'الرقم 07701234567';
      if (!dark) {
        c.student = StudentModel.fromMap({'id': 'S', 'name': 'علي حسين', 'phone': '0770'});
        c.studentToken = 'tok';
      }
      await t.pumpWidget(AppScope(controller: c, child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: dark ? AlinTheme.dark() : AlinTheme.light(),
        locale: const Locale('ar', 'IQ'),
        supportedLocales: const [Locale('ar', 'IQ')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const HomeShell(),
      )));
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      if (!dark) await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/h_header_$tag.png'));
      await t.tap(find.byTooltip('راسل الدعم'));
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 200));
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      }
      expect(find.text('مشكلة بالطلب'), findsOneWidget);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/h_sheet_${dark ? 'dark' : 'light'}_$tag.png'));
    });
  }
}
