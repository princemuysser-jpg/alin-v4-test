import '../core/supplier_stops.dart';
import 'business_repository.dart';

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
}
