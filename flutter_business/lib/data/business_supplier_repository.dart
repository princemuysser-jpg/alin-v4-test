import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supplier_closure.dart';
import '../core/supplier_stops.dart';
import 'business_repository.dart';

/// Plain Arabic text for a failed supplier action.
String supplierErrorText(Object e) {
  if (e is PostgrestException) {
    if (e.code == 'PGRST202') return 'هذي الخدمة تحتاج تحديث من إدارة المنصة';
    return e.message;
  }
  final text = '$e'.replaceFirst('Exception: ', '');
  return RegExp('[\u0600-\u06FF]').hasMatch(text)
      ? text
      : 'ما كدرنا نوصل للخدمة. تأكد من الإنترنت وعيد المحاولة';
}

List<Map<String, dynamic>> _rows(dynamic raw) => raw is List
    ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
    : <Map<String, dynamic>>[];

String? _day(DateTime? d) => d == null
    ? null
    : '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';

extension BusinessSupplierRepository on BusinessRepository {
  /// [status]: ready, unavailable, or null to undo.
  Future<void> supplierSetOrderStatus(
    String orderId,
    String? status, {
    bool stopProduct = true,
    String note = '',
  }) async {
    try {
      await client.rpc('alin_supplier_set_order_status', params: {
        'p_order_id': orderId,
        'p_status': status,
        'p_stop_product': stopProduct,
        'p_note': note.trim().isEmpty ? null : note.trim(),
      });
    } catch (e) {
      if ('$e'.contains('PGRST202')) {
        throw Exception('هذا الزر يحتاج تحديث من إدارة المنصة. بلّغهم بالتلفون هسه');
      }
      rethrow;
    }
  }

  /// Adds supplier name, phone, address and readiness to open orders.
  /// Never fails: the orders stay usable without it.
  Future<void> attachSupplierInfo(List<Map<String, dynamic>> orders) async {
    final ids = orders
        .where((o) => !const {'completed', 'delivered', 'cancelled', 'canceled', 'rejected'}
            .contains('${o['status']}'))
        // Only supplier orders ask the server, so other orders cost nothing.
        .where((o) => o['pickup_source_type'] == 'supplier')
        .map((o) => '${o['id']}')
        .take(500)
        .toList();
    if (ids.isEmpty) return;
    try {
      final raw = await client.rpc('alin_supplier_order_info', params: {'p_order_ids': ids});
      if (raw is List) {
        SupplierStop.attach(orders,
          raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList());
      }
    } catch (_) {
      // Shown without supplier details.
    }
  }

  /// Shops closed now. A supplier only gets his own.
  Future<List<SupplierClosure>> supplierClosures() async =>
      _rows(await client.rpc('alin_supplier_closures'))
          .map(SupplierClosure.fromRow)
          .nonNulls
          .toList();

  /// Closes until [reopenOn], or opens now when it is null.
  Future<void> supplierSetClosed(DateTime? reopenOn, {String note = '', String? supplierId}) async {
    await client.rpc('alin_supplier_set_closed', params: {
      'p_reopen_on': _day(reopenOn),
      'p_note': note.isEmpty ? null : note,
      'p_supplier_id': supplierId,
    });
  }

  /// [supplierId] is only for the manager; a supplier always gets his own.
  Future<Map<String, dynamic>> supplierStatement({
    DateTime? from,
    DateTime? to,
    String? supplierId,
  }) async {
    final raw = await client.rpc('alin_supplier_statement', params: {
      'p_from': _day(from),
      'p_to': _day(to),
      'p_supplier_id': supplierId,
    });
    if (raw is! Map) throw Exception('تعذر قراءة كشف الحساب');
    return Map<String, dynamic>.from(raw);
  }
}
