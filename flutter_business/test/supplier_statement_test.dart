import 'package:alin_business/core/supplier_statement_pdf.dart';
import 'package:alin_business/data/business_supplier_repository.dart';
import 'package:alin_business/screens/supplier_statement_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('ready periods, also across a new year', () {
    final now = DateTime(2027, 1, 3, 15);
    expect(SupplierStatementScreen.range('month', now), (DateTime(2027, 1), DateTime(2027, 1, 3)));
    expect(SupplierStatementScreen.range('last_month', now), (DateTime(2026, 12), DateTime(2026, 12, 31)));
    expect(SupplierStatementScreen.range('week', now), (DateTime(2026, 12, 28), DateTime(2027, 1, 3)));
    expect(SupplierStatementScreen.range('all', now), (null, null));
  });

  test('period text', () {
    expect(statementPeriod(null, null), 'كل الفترة');
    expect(statementPeriod(DateTime(2026, 12, 1), DateTime(2026, 12, 31)), 'من 2026/12/01 إلى 2026/12/31');
  });

  test('errors read as plain Arabic', () {
    expect(supplierErrorText(const PostgrestException(message: 'اكتب اسم المادة', code: 'P0001')), 'اكتب اسم المادة');
    expect(supplierErrorText(const PostgrestException(message: 'x', code: 'PGRST202')), contains('تحديث'));
    expect(supplierErrorText(Exception('SocketException')), contains('الإنترنت'));
  });
}
