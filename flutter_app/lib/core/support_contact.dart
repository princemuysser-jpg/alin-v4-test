/// WhatsApp support: finds the number and prepares the first message.
enum SupportTopic { order, item, problem, other }

/// Iraqi mobile number in international form, or empty.
/// The setting may hold a whole sentence around the number.
String supportWhatsappNumber(String raw) {
  var text = raw;
  for (var i = 0; i < 10; i++) {
    text = text.replaceAll('٠١٢٣٤٥٦٧٨٩'[i], '$i').replaceAll('۰۱۲۳۴۵۶۷۸۹'[i], '$i');
  }
  text = text.replaceAll(RegExp(r'(?<=\d)[ \-]+(?=\d)'), '');
  final match = RegExp(r'(?<!\d)(?:\+?964|00964)?0?(7\d{9})(?!\d)').firstMatch(text);
  return match == null ? '' : '964${match.group(1)}';
}

/// The number the way people in Iraq write it: 07XXXXXXXXX.
String supportLocalNumber(String international) =>
    international.startsWith('964') ? '0${international.substring(3)}' : international;

/// First message, always in Arabic because the platform's team reads it.
String supportMessage(
  SupportTopic topic, {
  String name = '',
  String orderNumber = '',
}) {
  final hello = name.trim().isEmpty ? 'مرحبا' : 'مرحبا، اني ${name.trim()}';
  final order = 'رقم الطلب: ${orderNumber.trim()}';
  return switch (topic) {
    SupportTopic.order => '$hello.\nوين صار طلبي؟\n$order',
    SupportTopic.problem => '$hello.\nعندي مشكلة بالطلب.\n$order\nالمشكلة: ',
    SupportTopic.item => '$hello.\nعندي سؤال عن ملزمة أو منتج.\nالاسم: ',
    SupportTopic.other => '$hello.\nعندي سؤال: ',
  };
}

Uri supportUri(String number, String message) =>
    Uri.parse('https://wa.me/$number?text=${Uri.encodeComponent(message)}');

/// Orders worth asking about: open ones first, otherwise the latest one.
List<Map<String, dynamic>> supportOrders(List<Map<String, dynamic>> rows) {
  final sorted = [...rows]..sort((a, b) => '${b['created_at'] ?? ''}'.compareTo('${a['created_at'] ?? ''}'));
  final numbered = sorted.where((r) => '${r['order_number'] ?? ''}'.trim().isNotEmpty).toList();
  const closed = {'completed', 'delivered', 'cancelled', 'canceled', 'rejected'};
  final open = numbered.where((r) => !closed.contains('${r['status'] ?? ''}'.trim().toLowerCase())).take(4).toList();
  return open.isNotEmpty ? open : numbered.take(1).toList();
}
