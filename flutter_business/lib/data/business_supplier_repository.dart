import 'package:supabase_flutter/supabase_flutter.dart';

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

  Future<List<Map<String, dynamic>>> supplierProposals() async =>
      _rows(await client.rpc('alin_supplier_proposals'));

  Future<void> supplierSubmitProposal(Map<String, dynamic> proposal) async {
    await client.rpc('alin_supplier_submit_proposal', params: {'p_proposal': proposal});
  }

  Future<void> supplierCancelProposal(String id) async {
    await client.rpc('alin_supplier_cancel_proposal', params: {'p_id': id});
  }

  Future<List<Map<String, dynamic>>> adminSupplierProposals() async =>
      _rows(await client.rpc('alin_admin_supplier_proposals'));

  Future<void> adminReviewSupplierProposal(
    String id, {
    required bool approve,
    String? productId,
    String? note,
  }) async {
    await client.rpc('alin_admin_review_supplier_proposal', params: {
      'p_id': id,
      'p_approve': approve,
      'p_product_id': productId,
      'p_note': note,
    });
  }

  /// [supplierId] is only for the manager; a supplier always gets his own.
  Future<Map<String, dynamic>> supplierStatement({
    DateTime? from,
    DateTime? to,
    String? supplierId,
  }) async {
    String? day(DateTime? d) => d == null
        ? null
        : '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';
    final raw = await client.rpc('alin_supplier_statement', params: {
      'p_from': day(from),
      'p_to': day(to),
      'p_supplier_id': supplierId,
    });
    if (raw is! Map) throw Exception('تعذر قراءة كشف الحساب');
    return Map<String, dynamic>.from(raw);
  }
}
