import 'package:alin_business/widgets/business_app_mark.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

String _assetOf(WidgetTester tester) {
  final image = tester.widget<Image>(find.byType(Image));
  return (image.image as AssetImage).assetName;
}

void main() {
  test('New Year season runs from 10 December to 15 January', () {
    expect(businessNewYearSeason(DateTime(2026, 12, 9)), isFalse);
    expect(businessNewYearSeason(DateTime(2026, 12, 10)), isTrue);
    expect(businessNewYearSeason(DateTime(2026, 12, 31)), isTrue);
    expect(businessNewYearSeason(DateTime(2027, 1, 15)), isTrue);
    expect(businessNewYearSeason(DateTime(2027, 1, 16)), isFalse);
    expect(businessNewYearSeason(DateTime(2027, 7, 1)), isFalse);
  });

  testWidgets('mark uses the festive image only in season', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: BusinessAppMark(size: 48, now: DateTime(2026, 12, 20))),
    );
    expect(_assetOf(tester), 'assets/brand/alin_mark_ny.png');
    await tester.pumpWidget(
      MaterialApp(home: BusinessAppMark(size: 48, now: DateTime(2027, 3, 1))),
    );
    expect(_assetOf(tester), 'assets/brand/alin_mark.png');
  });

  testWidgets('wide and square logos pick the right files', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: BusinessBrandLogo(width: 300, wide: true, now: DateTime(2027, 1, 2)),
      ),
    );
    expect(_assetOf(tester), 'assets/brand/alin_wide_ny.png');
    await tester.pumpWidget(
      MaterialApp(home: BusinessBrandLogo(width: 150, now: DateTime(2027, 2, 2))),
    );
    expect(_assetOf(tester), 'assets/brand/alin_square.png');
  });
}
