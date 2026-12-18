import 'package:alin_business/widgets/delivery_time_field.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('delivery time is saved only when it matters', () {
    expect(deliveryTimeValue('  خلال 24 ساعة ', null), {'delivery_time': 'خلال 24 ساعة'});
    expect(deliveryTimeValue('', null), isEmpty);
    expect(deliveryTimeValue('', {'delivery_time': 'خلال يومين'}), {'delivery_time': null});
    expect(deliveryTimeValue('', {'name': 'x'}), isEmpty);
  });

  test('missing database step gives a clear message', () {
    expect(
      deliveryTimeSaveError(Exception('column products.delivery_time does not exist')),
      contains('027'),
    );
    expect(deliveryTimeSaveError(Exception('خطأ آخر')), 'خطأ آخر');
  });
}
