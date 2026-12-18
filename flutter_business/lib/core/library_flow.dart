/// Next step for an order at a library (or a printer acting as one).
///
/// The library prepares every order. It hands pickup orders to the student
/// itself; a home delivery is handed over by the courier, so the library
/// does not close it.
class LibraryStep {
  final String label;
  final String nextStatus;
  final bool finishes;

  const LibraryStep(this.label, this.nextStatus, {this.finishes = false});
}

class LibraryFlow {
  static const newStatuses = {
    'new', 'pending', 'pending_admin', 'accepted',
  };
  static const preparingStatuses = {'processing', 'printing'};
  static const doneStatuses = {'completed', 'delivered'};
  static const closedStatuses = {
    'completed', 'delivered', 'cancelled', 'canceled', 'rejected',
  };

  static bool isDelivery(Map<String, dynamic> order) =>
      const {'home_delivery', 'courier', 'delivery'}
          .contains('${order['fulfillment_type']}'.toLowerCase()) ||
      '${order['delivery_type']}'.toLowerCase() == 'courier';

  static LibraryStep? next(Map<String, dynamic> order) {
    final status = '${order['status']}';
    if (newStatuses.contains(status)) {
      return const LibraryStep('ابدأ التجهيز', 'processing');
    }
    if (preparingStatuses.contains(status)) {
      return const LibraryStep('صار جاهز', 'ready');
    }
    if (status == 'ready' && !isDelivery(order)) {
      return const LibraryStep(
        'سلّمته للطالب',
        'completed',
        finishes: true,
      );
    }
    return null;
  }

  static bool canCancel(Map<String, dynamic> order) => stage(order) <= 2;

  static String label(Map<String, dynamic> order) {
    final status = '${order['status']}';
    if (isDelivery(order)) {
      return switch (status) {
        'new' || 'pending' || 'pending_admin' => 'توصيل: ينتظر مندوب',
        'assigned' => 'توصيل: تعيّن مندوب',
        'accepted' => 'توصيل: المندوب جاي ياخذه',
        'processing' || 'printing' => 'توصيل: قيد التجهيز',
        'ready' => 'توصيل: جاهز للمندوب',
        'picked_up' || 'out_for_delivery' => 'توصيل: ويا المندوب',
        'completed' || 'delivered' => 'توصيل: تسلّم',
        'cancelled' || 'canceled' => 'ملغي',
        'rejected' => 'مرفوض',
        _ => status,
      };
    }
    return switch (status) {
      'new' || 'pending' || 'pending_admin' || 'accepted' => 'جديد',
      'processing' || 'printing' => 'قيد التجهيز',
      'ready' => 'جاهز ينتظر الطالب',
      'completed' || 'delivered' => 'مسلّم',
      'cancelled' || 'canceled' => 'ملغي',
      'rejected' => 'مرفوض',
      'assigned' => 'تعيّن مندوب',
      'picked_up' || 'out_for_delivery' => 'ويا المندوب',
      _ => status,
    };
  }

  /// 0 new, 1 preparing, 2 ready, 3 done, 4 closed otherwise.
  static int stage(Map<String, dynamic> order) {
    final status = '${order['status']}';
    if (newStatuses.contains(status)) return 0;
    if (preparingStatuses.contains(status)) return 1;
    if (status == 'ready') return 2;
    if (doneStatuses.contains(status)) return 3;
    return 4;
  }
}
