import 'business_order_list.dart';

enum OrderAction {
  assignCourier,
  reassignCourier,
  startPreparing,
  markReady,
  handToCourier,
  startDelivery,
  complete,
}

/// The single next step shown to the manager for one customer order.
class OrderNextStep {
  final OrderAction action;
  final String label;

  /// Status sent to the server. Null for courier assignment.
  final String? target;

  /// False when the order is waiting for someone else.
  final bool needsManager;

  const OrderNextStep(
    this.action,
    this.label, {
    this.target,
    this.needsManager = true,
  });
}

/// Presentation rules only. The server still validates every transition.
class BusinessOrderFlow {
  static const _rank = {
    'new': 0, 'pending': 0, 'pending_admin': 0,
    'assigned': 1, 'accepted': 2,
    'processing': 3, 'printing': 3, 'ready': 4,
    'picked_up': 5, 'out_for_delivery': 6,
  };

  static String _statusOf(Map<String, dynamic> row) =>
      '${row['status'] ?? ''}'.trim().toLowerCase();

  static bool isDelivery(Map<String, dynamic> order) =>
      const {'home_delivery', 'courier', 'delivery'}
          .contains('${order['fulfillment_type']}'.toLowerCase()) ||
      '${order['delivery_type']}'.toLowerCase() == 'courier';

  static String courierId(Map<String, dynamic> order) {
    for (final row in [...BusinessOrderList.items(order), order]) {
      for (final key in const ['courier_id', 'delegate_id']) {
        final value = '${row[key] ?? ''}'.trim();
        if (value.isNotEmpty) return value;
      }
    }
    return '';
  }

  /// Least advanced open item, so one late item keeps the whole order visible.
  static String leadStatus(Map<String, dynamic> order) {
    final statuses = BusinessOrderList.items(order).map(_statusOf).toList();
    final open = statuses.where(_rank.containsKey).toList()
      ..sort((a, b) => _rank[a]!.compareTo(_rank[b]!));
    if (open.isNotEmpty) return open.first;
    if (statuses.contains('rejected')) return 'rejected';
    if (statuses.any(BusinessOrderList.deliveredStatuses.contains)) {
      return 'completed';
    }
    return statuses.isEmpty ? '' : statuses.first;
  }

  static OrderNextStep? next(Map<String, dynamic> order) {
    final status = leadStatus(order);
    final rank = _rank[status];
    if (isDelivery(order)) {
      if (status == 'rejected') {
        return const OrderNextStep(OrderAction.reassignCourier, 'حوّله لغيره');
      }
      if (rank == null) return null;
      if (rank <= 4 && courierId(order).isEmpty || rank == 0) {
        return const OrderNextStep(OrderAction.assignCourier, 'عيّن مندوب');
      }
      return switch (status) {
        'assigned' => const OrderNextStep(
          OrderAction.assignCourier,
          'غيّر المندوب',
          needsManager: false,
        ),
        'picked_up' => const OrderNextStep(
          OrderAction.startDelivery,
          'طلع للتوصيل',
          target: 'out_for_delivery',
          needsManager: false,
        ),
        'out_for_delivery' => const OrderNextStep(
          OrderAction.complete,
          'تم التسليم',
          target: 'completed',
          needsManager: false,
        ),
        _ => const OrderNextStep(
          OrderAction.handToCourier,
          'استلمه المندوب',
          target: 'picked_up',
          needsManager: false,
        ),
      };
    }
    if (rank == null) return null;
    if (rank <= 2) {
      return const OrderNextStep(
        OrderAction.startPreparing,
        'بلّش التجهيز',
        target: 'processing',
      );
    }
    if (rank == 3) {
      return const OrderNextStep(
        OrderAction.markReady,
        'صار جاهز',
        target: 'ready',
      );
    }
    return const OrderNextStep(
      OrderAction.complete,
      'تم التسليم',
      target: 'completed',
    );
  }

  /// Couriers can only be replaced before they collect the order.
  static bool canChangeCourier(Map<String, dynamic> order) {
    final rank = _rank[leadStatus(order)];
    return isDelivery(order) && rank != null && rank <= 4;
  }

  static List<String> stages(Map<String, dynamic> order) => isDelivery(order)
      ? const ['وصل', 'المندوب', 'استلمه', 'بالطريق', 'التسليم']
      : const ['وصل', 'التجهيز', 'جاهز', 'التسليم'];

  /// Index of the stage in progress; equals the list length when finished.
  static int stageIndex(Map<String, dynamic> order) {
    final status = leadStatus(order);
    final rank = _rank[status];
    if (rank == null) return status == 'completed' ? stages(order).length : 1;
    if (isDelivery(order)) {
      if (rank <= 1) return 1;
      if (rank <= 4) return 2;
      return rank == 5 ? 3 : 4;
    }
    return rank <= 3 ? 1 : 3;
  }

  static String _area(dynamic value) => '${value ?? ''}'
      .replaceAll(RegExp('[–—]'), '-')
      .split('-')
      .first
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ')
      .toLowerCase();

  /// Same comparison the server uses on the courier's own area list.
  static bool coversArea(Map<String, dynamic> courier, Map<String, dynamic> order) {
    final wanted = _area(order['delivery_area']);
    if (wanted.isEmpty) return true;
    final areas = courier['areas'];
    return _area(courier['area']) == wanted ||
        (areas is List && areas.any((value) => _area(value) == wanted));
  }
}
