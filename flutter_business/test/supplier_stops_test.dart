import 'package:alin_business/core/supplier_stops.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> row(String id, String title, String? state, {String sup = 'S1', String status = 'assigned'}) => {
  'id': id, 'status': status,
  SupplierStop.field: {'supplier_id': sup, 'name': 'مكتبة $sup', 'phone': '0770', 'area': 'كركوك',
    'landmark': null, 'title': title, 'supplier_status': state},
};

void main() {
  test('groups items by supplier and reports readiness', () {
    final stops = SupplierStop.of([
      row('1', 'دفتر', 'ready'), row('2', 'قلم', null), row('3', 'مقلمة', 'unavailable', sup: 'S2'),
      {'id': '4', 'title': 'ملزمة'},
    ]);
    expect(stops.length, 2);
    expect(stops.first.stateLabel, 'جاهز 1 من 2');
    expect(stops.first.address, 'كركوك');
    expect(stops.last.skip, isTrue);
  });

  test('a closed shop is announced until everything is collected', () {
    Map<String, dynamic> closed(String status, String? state) {
      final r = row('1', 'دفتر', state, status: status);
      (r[SupplierStop.field] as Map<String, dynamic>)['reopen_on'] = '2026-12-30';
      return r;
    }
    expect(SupplierStop.of([closed('assigned', null)]).single.stateLabel, 'المحل مسدود، يفتح الأربعاء 12/30');
    expect(SupplierStop.anyClosed([closed('assigned', null)]), isTrue);
    expect(SupplierStop.anyClosed([closed('picked_up', 'ready')]), isFalse);
    expect(SupplierStop.anyClosed([closed('assigned', 'unavailable')]), isFalse);
    expect(SupplierStop.anyClosed([row('2', 'قلم', null)]), isFalse);
  });

  test('cancelled items do not count', () {
    final items = [row('1', 'دفتر', 'ready'), row('2', 'قلم', 'unavailable', status: 'cancelled')];
    expect(SupplierStop.of(items).single.allReady, isTrue);
    expect(SupplierStop.anyUnavailable(items), isFalse);
  });

  test('attach matches by order id', () {
    final orders = <Map<String, dynamic>>[{'id': 'A'}, {'id': 'B'}];
    SupplierStop.attach(orders, [{'order_id': 'B', 'name': 'س'}]);
    expect(orders[0].containsKey(SupplierStop.field), isFalse);
    expect(orders[1][SupplierStop.field], isA<Map>());
  });
}
