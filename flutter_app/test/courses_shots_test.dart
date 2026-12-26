@Tags(['shots'])
library;

import 'dart:io';

import 'package:alin_flutter/core/alin_theme.dart';
import 'package:alin_flutter/core/app_scope.dart';
import 'package:alin_flutter/core/device_store.dart';
import 'package:alin_flutter/data/alin_repository.dart';
import 'package:alin_flutter/models/catalog.dart';
import 'package:alin_flutter/models/teacher_course.dart';
import 'package:alin_flutter/screens/store_screen.dart';
import 'package:alin_flutter/state/app_controller.dart';
import 'package:alin_flutter/widgets/course_card.dart';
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

final courses = [
  const TeacherCourse(id: 'C1', title: 'دورة مراجعة وزاري الرياضيات', teacherName: 'أ. مصطفى نعمت', subject: 'الرياضيات',
    grade: 'السادس الإعدادي', schedule: 'السبت والثلاثاء ٤ العصر', mode: 'حضوري', location: 'معهد النخبة، كركوك',
    price: 25000, seats: 30, phone: '07701234567', details: 'مراجعة شاملة لكل الفصول مع حل أسئلة الوزاري للسنوات السابقة، ويا ملزمة مجانية.'),
  const TeacherCourse(id: 'C2', title: 'دورة الفيزياء أونلاين', teacherName: 'أ. علي حسن', subject: 'الفيزياء',
    grade: 'الخامس العلمي', mode: 'أونلاين', price: 15000, phone: '07801112233'),
  const TeacherCourse(id: 'C3', title: 'دورة الإنكليزي للمبتدئين', teacherName: 'أ. سارة محمد', subject: 'الإنكليزي', mode: 'حضوري وأونلاين', price: 0),
];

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
    c.courses = courses;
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

  testWidgets('store home', (t) async {
    size(t);
    final c = await controller();
    await t.pumpWidget(app(c, const StoreScreen()));
    await t.pump(const Duration(milliseconds: 300));
    final heading = find.text('دورات الأساتذة');
    expect(heading, findsOneWidget);
    await t.scrollUntilVisible(heading, 300, scrollable: find.byType(Scrollable).first);
    await t.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/store_courses_$tag.png'));
  });

  testWidgets('course details', (t) async {
    size(t);
    final c = await controller();
    await t.pumpWidget(app(c, Builder(builder: (context) => Center(
      child: ElevatedButton(onPressed: () => showCourseDetails(context, courses.first), child: const Text('open')),
    ))));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/course_details_$tag.png'));
  });
}
