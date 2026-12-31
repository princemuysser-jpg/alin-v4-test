import 'package:alin_business/core/category_icon_key.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String key(String id, String type, String name) =>
      CategoryIconKey.of(id: id, type: type, name: name);

  test('original sections keep the names of the old website', () {
    expect(key('CAT-BOOKLETS', 'booklet', 'ملازم'), 'store_category_icon_booklet');
    expect(key('CAT-STATIONERY', 'stationery', 'قرطاسية'), 'store_category_icon_stationery');
    expect(key('CAT-GIFTS', 'gift', 'هدايا'), 'store_category_icon_gift');
    expect(key('__deals__', 'deal', 'عروض'), 'store_category_icon_deal');
  });

  test('books do not borrow the stationery picture', () {
    expect(key('CAT-BOOKS', 'stationery', 'كتب'), 'store_category_icon_category:CAT-BOOKS');
  });

  test('renaming an original section keeps its picture', () {
    expect(key('CAT-STATIONERY', 'stationery', 'قرطاسية ومدرسة'), 'store_category_icon_stationery');
    expect(key('C9', 'stationary', ' قرطاسية '), 'store_category_icon_stationery');
  });
}
