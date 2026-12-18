import 'package:alin_flutter/core/arabic_search.dart';
import 'package:alin_flutter/core/order_status.dart';
import 'package:alin_flutter/models/catalog.dart';
import 'package:alin_flutter/widgets/alin_icons.dart';
import 'package:flutter_test/flutter_test.dart';

StoreItem _product({int stock = 3, int packSize = 0, num? packPrice}) => StoreItem.product({
      'id': 'P1',
      'name': 'دفتر',
      'type': 'stationery',
      'category': 'قرطاسية',
      'price': 1000,
      'stock': stock,
      'pack_size': packSize,
      'pack_price': packPrice,
    }, const []);

void main() {
  test('Arabic search ignores spelling differences', () {
    expect(normalizeArabicSearch('ملزمه'), normalizeArabicSearch('ملزمة'));
    expect(normalizeArabicSearch('أسعار'), normalizeArabicSearch('اسعار'));
    expect(normalizeArabicSearch('مصطفى'), normalizeArabicSearch('مصطفي'));
    expect(normalizeArabicSearch('الرِّياضيات'), 'الرياضيات');
    expect(normalizeArabicSearch('  الصف   ٣ '), 'الصف 3');
  });

  test('cart line never goes over stock', () {
    expect(cartLineLimit(_product(stock: 3), 'unit', null), 3);
    expect(cartLineLimit(_product(stock: 0), 'unit', null), 0);
    expect(cartLineLimit(_product(stock: 500), 'unit', null), 50);
    expect(cartLineLimit(_product(stock: 25, packSize: 10, packPrice: 9000), 'pack', null), 2);
    final variant = VariantModel.fromMap({'id': 'V1', 'product_id': 'P1', 'name': 'أزرق', 'stock': 1});
    expect(cartLineLimit(_product(stock: 9), 'unit', variant), 1);
    final booklet = StoreItem.booklet({'id': 'B1', 'title': 'ملزمة', 'price': 5000});
    expect(cartLineLimit(booklet, 'unit', null), 50);
  });

  test('teacher names come from the store data', () {
    final data = BootstrapData.fromMap({
      'accounts': {
        'teachers': [
          {'id': 'T1', 'name': 'مصطفى نعمت'},
          {'id': '', 'name': 'بدون رقم'},
        ],
      },
    });
    expect(data.teacherNames, {'T1': 'مصطفى نعمت'});
  });

  test('order status and money read in Arabic', () {
    expect(orderStatusLabel('accepted'), 'تم قبول الطلب');
    expect(orderStatusLabel('OUT_FOR_DELIVERY'), 'بالطريق إليك');
    expect(orderStatusLabel('delivered'), 'مكتمل');
    expect(orderStatusLabel(''), 'جديد');
    expect(formatIqd(4500), '4,500 د.ع');
    expect(formatIqd('1250000.00'), '1,250,000 د.ع');
    expect(formatIqd(null), '');
  });

  test('prices are written with thousands separators', () {
    expect(groupedNumber(5500), '5,500');
    expect(groupedNumber(1250000), '1,250,000');
    expect(groupedNumber(750), '750');
    expect(_product().priceText, '1,000 د.ع');
  });

  test('teacher title is not doubled', () {
    expect(AlinIcons.teacherTitle('مصطفى نعمت'), 'أ. مصطفى نعمت');
    expect(AlinIcons.teacherTitle('استاذ مصطفى نعمت'), 'استاذ مصطفى نعمت');
    expect(AlinIcons.teacherTitle('أ. علي'), 'أ. علي');
    expect(AlinIcons.teacherTitle(''), '');
  });

  test('delivery time comes from products and booklets', () {
    final product = StoreItem.product({'id': 'P9', 'name': 'دفتر', 'price': 1000, 'delivery_time': ' خلال 24 ساعة '}, const []);
    final booklet = StoreItem.booklet({'id': 'B9', 'title': 'ملزمة', 'price': 5000, 'delivery_time': 'خلال يومين'});
    expect(product.deliveryTime, 'خلال 24 ساعة');
    expect(booklet.deliveryTime, 'خلال يومين');
    expect(_product().deliveryTime, '');
  });
}
