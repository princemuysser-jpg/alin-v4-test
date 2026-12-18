import 'dart:async';

import 'package:alin_business/core/business_login_error.dart';
import 'package:alin_business/widgets/business_login_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('businessLoginErrorText', () {
    test('takes the message out of the sign-in service answer', () {
      expect(
        businessLoginErrorText(FunctionException(
          status: 400,
          details: {'ok': false, 'error': 'اسم الدخول أو كلمة المرور غير صحيحة'},
          reasonPhrase: 'Bad Request',
        )),
        'اسم الدخول أو كلمة المرور غير صحيحة',
      );
      expect(
        businessLoginErrorText(FunctionException(
          status: 401,
          details: '{"ok":false,"error":"الحساب غير فعال"}',
        )),
        'الحساب غير فعال',
      );
    });

    test('falls back to plain Arabic', () {
      expect(
        businessLoginErrorText(FunctionException(status: 429)),
        contains('محاولات كثيرة'),
      );
      expect(
        businessLoginErrorText(FunctionException(status: 503)),
        contains('ما تستجيب'),
      );
      expect(businessLoginErrorText(TimeoutException('x')), contains('بطيء'));
      expect(
        businessLoginErrorText(Exception('ClientException: XMLHttpRequest error')),
        contains('الإنترنت'),
      );
      expect(businessLoginErrorText(Exception('الحساب غير مربوط')), 'الحساب غير مربوط');
      expect(businessLoginErrorText(Exception('{weird: true}')), 'تعذر تسجيل الدخول حالياً');
    });
  });

  group('BusinessLoginView', () {
    Future<List<String>> pump(
      WidgetTester tester,
      Size size, {
      double textScale = 1,
      bool busy = false,
      String? error,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final events = <String>[];
      final user = TextEditingController();
      final pass = TextEditingController();
      addTearDown(user.dispose);
      addTearDown(pass.dispose);
      await tester.pumpWidget(MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery(
            data: MediaQueryData(size: size, textScaler: TextScaler.linear(textScale)),
            child: BusinessLoginView(
              username: user,
              password: pass,
              busy: busy,
              loadingRecall: false,
              remember: false,
              error: error,
              savesPassword: false,
              onRememberChanged: (v) => events.add('remember:$v'),
              onSubmit: () => events.add('submit:${user.text}:${pass.text}'),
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

    for (final size in const [Size(320, 900), Size(390, 844), Size(820, 1180), Size(1440, 900)]) {
      testWidgets('lays out at ${size.width.toInt()}', (tester) async {
        final events = await pump(
          tester,
          size,
          error: 'اسم الدخول أو كلمة المرور غير صحيحة',
        );
        expect(tester.takeException(), isNull);
        expect(find.text('تسجيل الدخول'), findsOneWidget);
        await tester.enterText(find.byType(TextField).at(0), 'muysser');
        await tester.enterText(find.byType(TextField).at(1), 'secret123');
        final button = find.widgetWithText(FilledButton, 'دخول');
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.tap(find.byType(Switch));
        expect(events, ['submit:muysser:secret123', 'remember:true']);
        expect(find.text('اسم الدخول أو كلمة المرور غير صحيحة'), findsOneWidget);
      });
    }

    testWidgets('large text on a small phone', (tester) async {
      await pump(tester, const Size(320, 1600), textScale: 1.6, error: 'خطأ طويل نوعاً ما حتى نشوف إنه ينكسر على أكثر من سطر');
      expect(tester.takeException(), isNull);
    });

    testWidgets('busy locks the form and says so', (tester) async {
      final events = await pump(tester, const Size(390, 844), busy: true);
      expect(find.text('دا نسجّل دخولك…'), findsOneWidget);
      await tester.tap(find.byType(FilledButton), warnIfMissed: false);
      expect(events, isEmpty);
    });

    testWidgets('Tab moves from user name to password', (tester) async {
      final events = await pump(tester, const Size(1440, 900));
      await tester.tap(find.byType(TextField).at(0));
      await tester.pump();
      await tester.enterText(find.byType(TextField).at(0), 'muysser');
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final focused = FocusManager.instance.primaryFocus;
      final passwordField = tester.widget<TextField>(find.byType(TextField).at(1));
      expect(focused, passwordField.focusNode);
      expect(events, isEmpty);
    });

    testWidgets('password can be shown', (tester) async {
      await pump(tester, const Size(390, 844));
      await tester.tap(find.byTooltip('إظهار كلمة المرور'));
      await tester.pump();
      expect(find.byTooltip('إخفاء كلمة المرور'), findsOneWidget);
    });
  });
}
