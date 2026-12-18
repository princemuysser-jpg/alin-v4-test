/// Arabic wording for order statuses and money, shared by the student screens.
String orderStatusLabel(String raw) {
  switch (raw.trim().toLowerCase()) {
    case 'new':
    case 'pending':
      return 'جديد — بانتظار المراجعة';
    case 'accepted':
      return 'تم قبول الطلب';
    case 'assigned':
      return 'تم تعيين مندوب';
    case 'processing':
    case 'printing':
      return 'قيد التجهيز';
    case 'ready':
      return 'جاهز بالمكتبة';
    case 'picked_up':
      return 'استلمه المندوب';
    case 'out_for_delivery':
      return 'بالطريق إليك';
    case 'delivered':
    case 'completed':
      return 'مكتمل';
    case 'cancelled':
    case 'canceled':
      return 'ملغي';
    case 'rejected':
      return 'مرفوض';
    default:
      return raw.trim().isEmpty ? 'جديد' : raw.trim();
  }
}

/// 4500 -> "4,500 د.ع"
String formatIqd(dynamic value) {
  final number = value is num ? value : num.tryParse('$value');
  if (number == null) return '';
  final digits = number.round().abs().toString();
  final grouped = digits.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
  return '${number < 0 ? '-' : ''}$grouped د.ع';
}
