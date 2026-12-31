import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/alin_theme.dart';
import '../core/app_scope.dart';
import '../core/order_status.dart';
import '../core/support_contact.dart';

Future<void> showSupportSheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 560),
      backgroundColor: Theme.of(context).brightness == Brightness.dark ? AlinTheme.darkSurface : Colors.white,
      builder: (_) => const SupportSheet(),
    );

/// Asks what the student needs, then opens WhatsApp with the message written.
class SupportSheet extends StatefulWidget {
  const SupportSheet({super.key});

  @override
  State<SupportSheet> createState() => _SupportSheetState();
}

class _SupportSheetState extends State<SupportSheet> {
  List<Map<String, dynamic>> orders = [];
  String selected = '';
  bool _asked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_asked) return;
    _asked = true;
    _loadOrders();
  }

  Future<void> _loadOrders() async {
    final c = AppScope.of(context);
    if (c.student == null || (c.studentToken ?? '').isEmpty) return;
    try {
      final rows = supportOrders(await c.loadStudentOrders());
      if (!mounted || rows.isEmpty) return;
      setState(() {
        orders = rows;
        selected = '${rows.first['order_number']}';
      });
    } catch (_) {
      // The student can still write the order number himself.
    }
  }

  // Opens straight from the tap: phone browsers block it after a wait.
  Future<void> _open(String number, SupportTopic topic) async {
    final c = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final failed = c.tr(
      'ما انفتح الواتساب. راسلنا على ${supportLocalNumber(number)}',
      ku: 'واتساپ نەکرایەوە. بۆ ${supportLocalNumber(number)} بنووسە',
      en: 'WhatsApp did not open. Message us on ${supportLocalNumber(number)}',
    );
    var ok = false;
    try {
      ok = await launchUrl(
        supportUri(number, supportMessage(topic, name: c.student?.name ?? '', orderNumber: selected)),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {}
    if (mounted) navigator.pop();
    if (!ok) messenger.showSnackBar(SnackBar(content: Text(failed), duration: const Duration(seconds: 8)));
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final settings = c.bootstrap?.settings ?? const <String, dynamic>{};
    var number = supportWhatsappNumber('${settings['whatsapp'] ?? ''}');
    if (number.isEmpty) number = supportWhatsappNumber('${settings['platform_phone'] ?? ''}');
    final dark = Theme.of(context).brightness == Brightness.dark;
    final muted = dark ? AlinTheme.darkMuted : AlinTheme.muted;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              c.tr('شلون نكدر نساعدك؟', ku: 'چۆن یارمەتیت بدەین؟', en: 'How can we help?'),
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              number.isEmpty
                  ? c.tr('بيانات التواصل غير مضافة حالياً.', ku: 'زانیاری پەیوەندی بەردەست نییە.', en: 'Contact details are not available yet.')
                  : c.tr('اختار، وينفتح الواتساب والرسالة مكتوبة جاهزة.', ku: 'هەڵبژێرە، واتساپ دەکرێتەوە و نامەکە ئامادەیە.', en: 'Choose one. WhatsApp opens with the message ready.'),
              style: TextStyle(height: 1.6, color: muted),
            ),
            const SizedBox(height: 14),
            if (number.isNotEmpty) ...[
              if (orders.isNotEmpty) ...[
                Text(
                  orders.length == 1
                      ? c.tr('طلبك', ku: 'داواکارییەکەت', en: 'Your order')
                      : c.tr('عن أي طلب؟', ku: 'دەربارەی کام داواکاری؟', en: 'Which order?'),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                for (final order in orders) _order(order, dark, muted),
                const SizedBox(height: 8),
              ],
              _topic(number, SupportTopic.order, Icons.local_shipping_rounded, AlinTheme.softBlue, AlinTheme.blue,
                  c.tr('وين صار طلبي؟', ku: 'داواکارییەکەم لە کوێیە؟', en: 'Where is my order?'), dark),
              _topic(number, SupportTopic.item, Icons.menu_book_rounded, AlinTheme.softCyan, const Color(0xFF00798A),
                  c.tr('سؤال عن ملزمة أو منتج', ku: 'پرسیار دەربارەی مەلزەمە یان بەرهەم', en: 'Question about an item'), dark),
              _topic(number, SupportTopic.problem, Icons.report_problem_rounded, AlinTheme.softPink, const Color(0xFFB92F44),
                  c.tr('مشكلة بالطلب', ku: 'کێشە لە داواکاری', en: 'Problem with an order'), dark),
              _topic(number, SupportTopic.other, Icons.more_horiz_rounded, AlinTheme.softOrange, const Color(0xFF8A5A00),
                  c.tr('شي ثاني', ku: 'شتێکی تر', en: 'Something else'), dark),
            ],
          ],
        ),
      ),
    );
  }

  Widget _order(Map<String, dynamic> order, bool dark, Color muted) {
    final number = '${order['order_number']}';
    final on = number == selected;
    final accent = dark ? AlinTheme.darkBlue : AlinTheme.blue;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => setState(() => selected = number),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              width: on ? 1.8 : 1,
              color: on ? accent : (dark ? AlinTheme.darkLine : AlinTheme.line),
            ),
          ),
          child: Row(
            children: [
              Icon(on ? Icons.check_circle_rounded : Icons.circle_outlined, color: on ? accent : muted, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${order['item_name'] ?? 'طلب'}',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text(orderStatusLabel('${order['status'] ?? ''}'),
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: accent)),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(number, maxLines: 1, textDirection: TextDirection.ltr, style: TextStyle(fontSize: 12.5, color: muted)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topic(String number, SupportTopic topic, IconData icon, Color soft, Color tone, String label, bool dark) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: dark ? AlinTheme.darkSurface2 : soft,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => _open(number, topic),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              child: Row(
                children: [
                  Icon(icon, color: dark ? AlinTheme.darkInk : tone, size: 26),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(label,
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: dark ? AlinTheme.darkInk : tone)),
                  ),
                  Icon(Icons.arrow_forward_ios_rounded, size: 15, color: dark ? AlinTheme.darkMuted : tone),
                ],
              ),
            ),
          ),
        ),
      );
}
