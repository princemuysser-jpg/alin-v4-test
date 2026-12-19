import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:alin_business/widgets/revenue_split_editor.dart';

void main() {
  test('amount and percent convert both ways', () {
    expect(splitAmount(10000, 20), 2000);
    expect(splitPercentFromAmount(10000, 2500), 25);
    expect(splitPercentFromAmount(7000, 2000), 28.57);
    expect(splitPercentFromAmount(0, 500), 0);
    expect(splitPercentText(20.0), '20');
    expect(splitPercentText(12.5), '12.5');
  });

  test('split must total 100, small rounding goes to the platform', () {
    expect(normalizeSplit([20, 50, 30]), [20, 50, 30]);
    expect(normalizeSplit([33.33, 33.33, 33.33]), [33.34, 33.33, 33.33]);
    expect(normalizeSplit([20, 50, 20]), isNull);
    expect(normalizeSplit([20, null, 80]), isNull);
    expect(normalizeSplit([120, -20]), isNull);
  });

  testWidgets('typing an amount fills the percent, and the reverse', (tester) async {
    final price = TextEditingController(text: '10000');
    final p = TextEditingController(text: '20');
    final t = TextEditingController(text: '50');
    final l = TextEditingController(text: '30');
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: RevenueSplitEditor(price: price, parties: [
        SplitParty('المنصة', p, Icons.store),
        SplitParty('المدرس', t, Icons.school),
        SplitParty('المكتبة', l, Icons.print),
      ]),
    ))));
    expect(find.text('2000'), findsOneWidget);
    expect(find.textContaining('المجموع 100%'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(3), '6000');
    await tester.pump();
    expect(t.text, '60');
    expect(find.textContaining('زايد 10%'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(5), '1000');
    await tester.pump();
    expect(l.text, '10');
    await tester.enterText(find.byType(TextField).at(0), '35');
    await tester.pump();
    expect(find.textContaining('باقي 5%'), findsOneWidget);
    await tester.tap(find.text('الباقي للمنصة'));
    await tester.pump();
    expect(p.text, '30');
    expect(find.textContaining('المجموع 100%'), findsOneWidget);

    price.text = '20000';
    await tester.pump();
    expect(find.text('6000'), findsOneWidget);
    expect(find.text('12000'), findsOneWidget);
  });
}
