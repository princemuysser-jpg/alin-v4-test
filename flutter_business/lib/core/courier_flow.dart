/// The courier's next step for an order, in delivery order.
class CourierStep {
  final String label;
  final String nextStatus;
  final bool canReject;
  final bool finishes;

  const CourierStep(
    this.label,
    this.nextStatus, {
    this.canReject = false,
    this.finishes = false,
  });
}

class CourierFlow {
  static const newStatuses = {'assigned', 'new', 'pending', 'pending_admin'};
  static const deliveringStatuses = {'out_for_delivery', 'out_delivery'};
  static const doneStatuses = {'completed', 'delivered'};

  static CourierStep? next(String status) => switch (status) {
    'assigned' || 'new' || 'pending' || 'pending_admin' =>
      const CourierStep('قبول الطلب', 'accepted', canReject: true),
    'accepted' => const CourierStep('استلمت الطلب من المكتبة', 'picked_up'),
    'picked_up' => const CourierStep('بدء التوصيل للطالب', 'out_for_delivery'),
    'out_for_delivery' || 'out_delivery' =>
      const CourierStep('سلّمت الطلب واستلمت الفلوس', 'completed', finishes: true),
    _ => null,
  };

  /// 0 waiting for you, 1 accepted, 2 picked up, 3 on the way, 4 done.
  static int stage(String status) => switch (status) {
    'accepted' => 1,
    'picked_up' => 2,
    'out_for_delivery' || 'out_delivery' => 3,
    'completed' || 'delivered' => 4,
    _ => 0,
  };

  static const stageLabels = ['جديد', 'مقبول', 'مستلم', 'بالطريق', 'مسلّم'];

  /// Lower comes first on the courier's home: what is on the road, then what
  /// is in hand, then what waits for acceptance.
  static int urgency(String status) => switch (status) {
    'out_for_delivery' || 'out_delivery' => 0,
    'picked_up' => 1,
    'accepted' => 2,
    'assigned' || 'new' || 'pending' || 'pending_admin' => 3,
    'ready' => 4,
    _ => 5,
  };

  static String label(String status) => switch (status) {
    'new' => 'جديد',
    'pending' || 'pending_admin' => 'بانتظار التعيين',
    'assigned' => 'ينتظر قبولك',
    'accepted' => 'مقبول',
    'ready' => 'جاهز بالمكتبة',
    'processing' || 'printing' => 'قيد التجهيز',
    'picked_up' => 'مستلم منك',
    'out_for_delivery' || 'out_delivery' => 'بالطريق',
    'completed' || 'delivered' => 'مسلّم',
    'cancelled' || 'canceled' => 'ملغي',
    'rejected' => 'مرفوض',
    'available' => 'متاح',
    'busy' => 'مشغول',
    'offline' => 'خارج الخدمة',
    _ => status,
  };
}
