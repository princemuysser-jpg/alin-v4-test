import 'package:alin_business/core/pack_pricing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('set price is explained against the single price', () {
    final text = packSummary(unitPrice: 500, packSize: 12, packPrice: 4000)!;
    expect(text, contains('333'));
    expect(text, contains('2,000'));
    expect(packSummary(unitPrice: 500, packSize: 12, packPrice: 6500), contains('انتبه'));
    expect(packSummary(unitPrice: 500, packSize: 1, packPrice: 4000), isNull);
    expect(packSummary(unitPrice: 0, packSize: 12, packPrice: 4000), isNull);
  });

  test('pieces count every piece in a set', () {
    expect(orderPieces({'qty': 2, 'pack_size': 12}), 24);
    expect(orderPieces({'qty': 3}), 3);
    expect(orderPieces({'qty': null, 'pack_size': 12}), 12);
  });
}
