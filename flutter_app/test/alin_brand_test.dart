import 'package:flutter_test/flutter_test.dart';
import 'package:alin_flutter/core/alin_brand.dart';

void main() {
  test('New Year logo shows from 10 December to 15 January only', () {
    expect(alinNewYearSeason(DateTime(2026, 12, 9)), isFalse);
    expect(alinNewYearSeason(DateTime(2026, 12, 18)), isTrue);
    expect(alinNewYearSeason(DateTime(2027, 1, 15)), isTrue);
    expect(alinNewYearSeason(DateTime(2027, 1, 16)), isFalse);
    expect(AlinBrand.logoFor(DateTime(2026, 12, 25)), 'assets/images/alin_logo_ny.png');
    expect(AlinBrand.iconFor(DateTime(2026, 12, 25)), 'assets/images/alin_icon_ny.png');
    expect(AlinBrand.logoFor(DateTime(2027, 3, 1)), 'assets/images/alin_logo.png');
    expect(AlinBrand.iconFor(DateTime(2027, 3, 1)), 'assets/images/alin_icon.png');
  });
}
