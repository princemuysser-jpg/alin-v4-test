import 'package:flutter/material.dart';

/// «مدة التوصيل» typed by the admin for a product or booklet, e.g. «خلال 24 ساعة».
/// Shown to students in the store under the price. Empty means nothing is shown.
class DeliveryTimeField extends StatelessWidget {
  final TextEditingController controller;
  const DeliveryTimeField({super.key, required this.controller});

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        maxLength: 60,
        decoration: const InputDecoration(
          labelText: 'مدة التوصيل — اختياري',
          hintText: 'مثال: خلال 24 ساعة',
          helperText: 'تطلع للطالب بالمتجر تحت السعر. اتركها فارغة إذا ما تريدها.',
          prefixIcon: Icon(Icons.local_shipping_outlined),
        ),
      );
}

/// Value to save. Sent only when typed, or when the row already has the column,
/// so saving keeps working even before the database step has been run.
Map<String, dynamic> deliveryTimeValue(String text, Map<String, dynamic>? existing) {
  final value = text.trim();
  if (value.isEmpty && !(existing?.containsKey('delivery_time') ?? false)) return const {};
  return {'delivery_time': value.isEmpty ? null : value};
}

/// Clear message if the database step for delivery time has not been run yet.
String deliveryTimeSaveError(Object error) {
  final text = '$error'.replaceFirst('Exception: ', '');
  if (text.contains('delivery_time')) {
    return 'حقل مدة التوصيل يحتاج تشغيل أمر قاعدة البيانات 027 أولاً.';
  }
  return text;
}
