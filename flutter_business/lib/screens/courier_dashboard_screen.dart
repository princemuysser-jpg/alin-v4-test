import 'dart:async';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/services.dart';
import '../core/business_order_chime.dart';
import '../core/business_format.dart';
import '../core/courier_flow.dart';
import '../core/courier_navigation.dart';
import '../data/business_courier_repository.dart';
import '../data/business_supplier_repository.dart';
import '../data/business_finance_repository.dart';
import '../data/business_notification_repository.dart';
import '../data/business_repository.dart';
import '../models/business_account.dart';
import '../widgets/content_identity.dart';
import '../widgets/alin_slip_print.dart';
import '../widgets/business_brand.dart';
import '../widgets/business_app_mark.dart';
import '../widgets/courier_home_view.dart';
import '../widgets/courier_order_card.dart';
import '../widgets/grouped_order_receipt_list.dart';
import 'business_notifications_screen.dart';
import 'business_party_finance_screen.dart';
import 'courier_profile_screen.dart';

// Courier old-web parity Build 17

class CourierDashboardScreen extends StatefulWidget {
  final BusinessRepository repository;
  final BusinessAccount account;
  final Future<void> Function() onLogout;

  const CourierDashboardScreen({
    super.key,
    required this.repository,
    required this.account,
    required this.onLogout,
  });

  @override
  State<CourierDashboardScreen> createState() => _CourierDashboardScreenState();
}

class _CourierDashboardScreenState extends State<CourierDashboardScreen> {
  List<Map<String, dynamic>> orderRows = [];
  bool loading = true;
  String? error;
  String filter = 'home';
  String receiptSearch = '';
  String orderSearch = '';
  String orderStageFilter = 'all';
  String availability = 'available';
  int unreadNotifications = 0;
  Timer? _notificationRefreshTimer;
  bool _notificationRefreshBusy = false;
  Map<String, dynamic> financeSummary = {};
  String courierArea = '';
  List<String> courierAreas = [];
  final Set<String> busyOrders = {};

  static const doneStatuses = {'completed', 'delivered'};
  static const closedStatuses = {
    'completed',
    'delivered',
    'cancelled',
    'rejected',
  };

  @override
  void initState() {
    super.initState();
    load();
    _notificationRefreshTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      _refreshCourierInbox();
    });
  }

  Future<void> _refreshCourierInbox() async {
    if (_notificationRefreshBusy || !mounted) return;
    _notificationRefreshBusy = true;
    try {
      final unread = await widget.repository.businessNotificationUnreadCount();
      BusinessOrderChime.unread(unread);
      if (mounted && unread != unreadNotifications) {
        setState(() => unreadNotifications = unread);
        await load();
      }
    } catch (_) {
      // Keep courier orders functional if the notifications endpoint is offline.
    } finally {
      _notificationRefreshBusy = false;
    }
  }

  @override
  void dispose() {
    _notificationRefreshTimer?.cancel();
    super.dispose();
  }

  num number(dynamic value) => num.tryParse('$value') ?? 0;
  String money(dynamic value) => BusinessFormat.money(value);

  String _groupKey(Map<String, dynamic> row) {
    final group = '${row['checkout_group_id'] ?? ''}'.trim();
    if (group.isNotEmpty) return 'group:$group';
    final request = '${row['checkout_request_key'] ?? ''}'.trim();
    if (request.isNotEmpty) return 'request:$request';
    return 'single:${row['id']}';
  }

  List<Map<String, dynamic>> get groupedOrders {
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final row in orderRows) {
      groups
          .putIfAbsent(_groupKey(row), () => <Map<String, dynamic>>[])
          .add(row);
    }

    final result = <Map<String, dynamic>>[];
    for (final entry in groups.entries) {
      final rows = entry.value;
      rows.sort(
        (a, b) =>
            '${a['created_at'] ?? ''}'.compareTo('${b['created_at'] ?? ''}'),
      );
      final anchor = rows.firstWhere(
        (row) =>
            number(row['delivery_fee']) > 0 || number(row['courier_fee']) > 0,
        orElse: () => rows.first,
      );
      final statuses = rows.map((e) => '${e['status'] ?? 'assigned'}').toSet();
      final combined = Map<String, dynamic>.from(anchor);
      combined['_group_key'] = entry.key;
      combined['_items'] = rows;
      combined['_item_count'] = rows.length;
      combined['_qty_count'] = rows.fold<num>(
        0,
        (sum, row) => sum + number(row['qty'] ?? 1),
      );
      combined['_group_total'] = rows.fold<num>(
        0,
        (sum, row) => sum + number(row['total']),
      );
      combined['_delivery_fee'] = rows.fold<num>(
        0,
        (sum, row) => sum + number(row['delivery_fee']),
      );
      combined['_courier_fee'] = rows.fold<num>(0, (sum, row) {
        final value =
            row['courier_fee'] ??
            row['courier_profit'] ??
            row['delegate_profit'];
        return sum + number(value);
      });
      combined['_mixed_status'] = statuses.length > 1;
      result.add(combined);
    }
    return result;
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final rows = await widget.repository.courierGroupedOrderRows(
        widget.account.id,
      );
      await widget.repository.attachSupplierInfo(rows);
      Map<String, dynamic> profile = {};
      try {
        profile = await widget.repository.courierProfile();
      } catch (_) {
        // Orders stay usable even if the courier profile cannot be read.
      }
      Map<String, dynamic> finance = {};
      try {
        finance = await widget.repository.financePartySummaryV2(
          role: 'delegate',
          partyId: widget.account.id,
        );
      } catch (_) {
        // Orders must remain usable even if the finance summary is unavailable.
      }
      var unread = unreadNotifications;
      try {
        unread = await widget.repository.businessNotificationUnreadCount();
        BusinessOrderChime.unread(unread);
      } catch (_) {
        // Notifications must not block the courier dashboard.
      }
      if (!mounted) return;
      final rawAreas = profile['areas'];
      final areas = rawAreas is List
          ? rawAreas.map((e) => '$e'.trim()).where((e) => e.isNotEmpty).toList()
          : <String>[];
      setState(() {
        orderRows = rows;
        availability = '${profile['availability'] ?? availability}';
        courierArea = '${profile['area'] ?? ''}'.trim();
        courierAreas = areas;
        financeSummary = finance;
        unreadNotifications = unread;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => error = '$e'.replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  bool isDone(Map<String, dynamic> o) =>
      doneStatuses.contains('${o['status']}');
  bool isClosed(Map<String, dynamic> o) =>
      closedStatuses.contains('${o['status']}');

  int areaPriority(Map<String, dynamic> order) {
    final area = '${order['delivery_area'] ?? ''}'.trim().toLowerCase();
    if (area.isEmpty) return 2;
    final preferred = <String>{
      if (courierArea.isNotEmpty) courierArea.toLowerCase(),
      ...courierAreas.map((e) => e.toLowerCase()),
    };
    return preferred.contains(area) ? 0 : 1;
  }

  List<Map<String, dynamic>> get visibleOrders {
    final grouped = groupedOrders;
    Iterable<Map<String, dynamic>> rows;
    if (filter == 'completed') {
      rows = grouped.where(isDone);
    } else if (filter == 'all') {
      rows = grouped;
    } else {
      rows = grouped.where((o) => !isClosed(o));
      if (orderStageFilter != 'all') {
        rows = rows.where((o) => _matchesOrderStage(o, orderStageFilter));
      }
    }

    final query = orderSearch.trim().toLowerCase();
    if (query.isNotEmpty) {
      rows = rows.where((order) {
        final items = ((order['_items'] as List?) ?? const <dynamic>[])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        final searchable = <String>[
          '${order['order_number'] ?? ''}',
          '${order['id'] ?? ''}',
          '${order['student_name'] ?? ''}',
          '${order['student_phone'] ?? ''}',
          '${order['delivery_area'] ?? ''}',
          '${order['delivery_landmark'] ?? ''}',
          '${order['pickup_source_label'] ?? ''}',
          ...items.map((e) => '${e['title'] ?? ''}'),
        ].join(' ').toLowerCase();
        return searchable.contains(query);
      });
    }

    final list = rows.toList();
    list.sort((a, b) {
      final p = areaPriority(a).compareTo(areaPriority(b));
      if (p != 0) return p;
      final ad = DateTime.tryParse('${a['created_at'] ?? ''}');
      final bd = DateTime.tryParse('${b['created_at'] ?? ''}');
      if (ad != null && bd != null) return bd.compareTo(ad);
      return 0;
    });
    return list;
  }

  bool _matchesOrderStage(Map<String, dynamic> order, String stage) {
    final statuses = ((order['_items'] as List?) ?? const <dynamic>[])
        .whereType<Map>()
        .map((e) => '${e['status'] ?? ''}')
        .where((e) => e.isNotEmpty)
        .toSet();
    if (statuses.isEmpty) statuses.add('${order['status'] ?? ''}');

    return switch (stage) {
      'new' => statuses.any(
          (s) => const {'assigned', 'new', 'pending', 'pending_admin'}.contains(s),
        ),
      'accepted' => statuses.any((s) => s == 'accepted'),
      'picked_up' => statuses.any((s) => s == 'picked_up'),
      'delivery' => statuses.any(
          (s) => const {'out_for_delivery', 'out_delivery'}.contains(s),
        ),
      _ => true,
    };
  }

  int _stageCount(List<Map<String, dynamic>> grouped, String stage) {
    return grouped
        .where((o) => !isClosed(o))
        .where((o) => _matchesOrderStage(o, stage))
        .length;
  }

  String statusLabel(String status) => CourierFlow.label(status);

  Future<void> setAvailability(String value) async {
    try {
      await widget.repository.courierSetAvailability(value);
      if (!mounted) return;
      setState(() => availability = value);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('تم تحديث حالة المندوب')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e'.replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> transition(
    Map<String, dynamic> order,
    String status, {
    String reason = '',
  }) async {
    final id = '${order['id']}';
    final key = '${order['_group_key'] ?? id}';
    if (busyOrders.contains(key)) return;
    setState(() => busyOrders.add(key));
    try {
      await widget.repository.courierTransitionGroup(
        id,
        status,
        reason: reason,
      );
      await load();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('تم تحديث الطلب بالكامل')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e'.replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => busyOrders.remove(key));
    }
  }

  Future<String?> askText(String title, {String hint = ''}) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          maxLines: 4,
          decoration: InputDecoration(hintText: hint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> reject(Map<String, dynamic> order) async {
    final reason = await askText('سبب رفض الطلب', hint: 'اكتب سبب الرفض');
    if (reason == null || reason.length < 2) return;
    await transition(order, 'rejected', reason: reason);
  }

  Future<void> sendNote(Map<String, dynamic> order) async {
    final note = await askText('ملاحظة للإدارة', hint: 'اكتب الملاحظة');
    if (note == null || note.length < 2) return;
    try {
      await widget.repository.courierSetNoteGroup('${order['id']}', note);
      await load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم إرسال الملاحظة لكل الطلب')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e'.replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> openPhone(String phone) async {
    final clean = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (clean.isEmpty) return;
    await launchUrl(Uri.parse('tel:$clean'));
  }

  Future<void> openWhatsApp(String phone) async {
    var clean = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (clean.startsWith('0')) clean = '964${clean.substring(1)}';
    if (clean.isEmpty) return;
    await launchUrl(
      Uri.parse('https://wa.me/$clean'),
      mode: LaunchMode.externalApplication,
    );
  }

  Future<void> openMap(Map<String, dynamic> order, {bool useWaze = false}) async {
    final target = CourierNavigationTarget.fromOrder(order);
    final uri = useWaze ? target.wazeUrl : target.navigationUrl;
    if (uri == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لا يوجد موقع لهذا الطلب؛ اتصل بالطالب لتأكيد العنوان.')),
      );
      return;
    }
    if (target.needsConfirmation && mounted) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('تأكد من موقع التوصيل'),
          content: Text(target.hasCoordinates
              ? 'دقة الموقع ${target.qualityLabel}. تأكد من الطالب قبل الانطلاق.'
              : 'الطلب بلا GPS دقيق. راح نفتح موقع أو عنوان تقريبي؛ تأكد من الطالب.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('فتح الخريطة')),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw StateError('تعذر فتح تطبيق الخرائط');
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر فتح الخرائط؛ انسخ الإحداثيات وجرب مجدداً.')),
      );
    }
  }

  Future<void> copyDeliveryCoordinates(Map<String, dynamic> order) async {
    final coordinates = CourierNavigationTarget.fromOrder(order).coordinatesForCopy;
    if (coordinates == null) return;
    await Clipboard.setData(ClipboardData(text: coordinates));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم نسخ إحداثيات موقع الطالب')),
    );
  }


  static const tabs = ['home', 'active', 'completed', 'receipts'];

  static ContentSection sectionOf(String tab) => switch (tab) {
    'active' => ContentSection.courierActive,
    'completed' => ContentSection.courierCompleted,
    'receipts' => ContentSection.courierReceipts,
    _ => ContentSection.courierHome,
  };

  ContentIdentity get ident => ContentIdentity.of(sectionOf(filter));

  Widget _courierSidebarItem(String value, String title, {int? badge}) {
    final selected = filter == value;
    final id = ContentIdentity.of(sectionOf(value));
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: selected ? Colors.white.withValues(alpha: .16) : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _selectCourierTab(value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: selected
                ? Colors.white.withValues(alpha: .22) : Colors.transparent),
            ),
            child: Row(children: [
              Container(
                width: 34, height: 34,
                decoration: BoxDecoration(
                  gradient: id.gradient,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: Colors.white.withValues(
                    alpha: selected ? .55 : .18)),
                ),
                child: Icon(id.icon, color: Colors.white, size: 19),
              ),
              const SizedBox(width: 11),
              Expanded(child: Text(title, style: TextStyle(
                color: Colors.white,
                fontWeight: selected ? FontWeight.w900 : FontWeight.w700))),
              if (badge != null && badge > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: ContentIdentity.alinOrange,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text('$badge', style: const TextStyle(
                    color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900)),
                )
              else if (selected)
                Container(
                  width: 7, height: 7,
                  decoration: const BoxDecoration(
                    color: ContentIdentity.alinOrange, shape: BoxShape.circle),
                ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _mobileBar(int openCount) {
    final id = ident;
    return NavigationBarTheme(
      data: NavigationBarThemeData(
        labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
          fontSize: 11.5,
          fontWeight: s.contains(WidgetState.selected)
            ? FontWeight.w900 : FontWeight.w600,
          color: s.contains(WidgetState.selected)
            ? id.deep : BusinessBrand.muted,
        )),
        iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
          color: s.contains(WidgetState.selected)
            ? id.accent : BusinessBrand.muted,
        )),
      ),
      child: NavigationBar(
        height: 68,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.black26,
        elevation: 6,
        indicatorColor: id.soft,
        animationDuration: const Duration(milliseconds: 350),
        selectedIndex: tabs.indexOf(filter).clamp(0, tabs.length - 1),
        onDestinationSelected: (index) => _selectCourierTab(tabs[index]),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard_rounded), label: 'الرئيسية'),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: openCount > 0,
              label: Text('$openCount'),
              backgroundColor: ContentIdentity.alinOrange,
              child: const Icon(Icons.local_shipping_outlined),
            ),
            selectedIcon: const Icon(Icons.local_shipping_rounded),
            label: 'الطلبات',
          ),
          const NavigationDestination(icon: Icon(Icons.task_alt_outlined),
            selectedIcon: Icon(Icons.task_alt_rounded), label: 'المكتملة'),
          const NavigationDestination(icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long_rounded), label: 'الوصولات'),
        ],
      ),
    );
  }

  Widget _hero(List<Map<String, dynamic>> grouped, {
    required int newCount,
    required int inDelivery,
    required int deliveredToday,
    required num earned,
  }) {
    String n(num v) => loading ? '…' : BusinessFormat.grouped(v);
    String m(num v) => loading ? '…' : money(v);
    final done = grouped.where(isDone).toList();
    return switch (filter) {
      'active' => ContentHero(
        section: ContentSection.courierActive,
        stats: [
          ContentStat('كل المفتوحة', n(grouped.where((o) => !isClosed(o)).length),
            onTap: () => setState(() => orderStageFilter = 'all')),
          ContentStat('جديدة', n(newCount),
            onTap: () => setState(() => orderStageFilter = 'new')),
          ContentStat('بالطريق', n(inDelivery),
            onTap: () => setState(() => orderStageFilter = 'delivery')),
        ],
        onRefresh: load,
      ),
      'completed' => ContentHero(
        section: ContentSection.courierCompleted,
        stats: [
          ContentStat('كل المكتملة', n(done.length)),
          ContentStat('سلّمت اليوم', n(deliveredToday)),
          ContentStat('أجورك', m(earned)),
        ],
        onRefresh: load,
      ),
      _ => ContentHero(
        section: ContentSection.courierReceipts,
        stats: [
          ContentStat('عدد الوصولات', n(done.length)),
          ContentStat('مبالغ الطلبات', m(done.fold<num>(0,
            (sum, o) => sum + number(o['_group_total'])))),
          ContentStat('أجرة التوصيل', m(done.fold<num>(0,
            (sum, o) => sum + number(o['_courier_fee'])))),
        ],
        onRefresh: load,
      ),
    };
  }

  /// Two columns of cards on wide screens, one on phones.
  Widget _grid(List<Widget> cards) => LayoutBuilder(builder: (context, box) {
    if (box.maxWidth < 860 || cards.length < 2) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [for (final c in cards) Padding(
          padding: const EdgeInsets.only(bottom: 10), child: c)]);
    }
    final w = (box.maxWidth - 12) / 2;
    return Wrap(spacing: 12, runSpacing: 12, children: [
      for (final c in cards) SizedBox(width: w, child: c),
    ]);
  });

  Widget _courierSidebarAction(
    IconData icon,
    String title,
    VoidCallback onTap,
  ) => TextButton.icon(
    onPressed: onTap,
    style: TextButton.styleFrom(alignment: Alignment.centerRight),
    icon: Icon(icon, size: 19, color: Colors.white70),
    label: Text(
      title,
      style: const TextStyle(
        color: Colors.white70,
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  Widget _courierSidebar() => Container(
    width: 252,
    decoration: const BoxDecoration(gradient: BusinessBrand.heroGradient),
    child: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(15, 22, 15, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  const Row(
                    children: [
                      BusinessAppMark(size: 47),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'منصة آلين',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              'بوابة المندوب',
                              style: TextStyle(
                                color: Color(0xFFA9DCD8),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .09),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: .10),
                      ),
                    ),
                    child: Row(
                      children: [
                        const CircleAvatar(
                          backgroundColor: Color(0xFF31647A),
                          child: Icon(
                            Icons.delivery_dining_rounded,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.account.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const Text(
                                'حساب المندوب',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 25),
                  const Padding(
                    padding: EdgeInsetsDirectional.only(start: 9, bottom: 10),
                    child: Text(
                      'مساحة العمل',
                      style: TextStyle(
                        color: Color(0xFFA5BCCD),
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  _courierSidebarItem('home', 'الرئيسية'),
                  _courierSidebarItem('active', 'طلبات التوصيل',
                    badge: groupedOrders.where((o) => !isClosed(o)).length),
                  _courierSidebarItem('completed', 'المكتملة'),
                  _courierSidebarItem('receipts', 'الوصولات'),
                  const SizedBox(height: 10),
                  FilledButton.tonalIcon(
                    onPressed: () => _selectCourierTab('finance'),
                    icon: const Icon(Icons.account_balance_wallet_rounded),
                    label: const Text('الحسابات والتسويات'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFDDF8F0),
                      foregroundColor: BusinessBrand.navy,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ],
              ),
            ),
            Divider(color: Colors.white.withValues(alpha: .18)),
            _courierSidebarAction(
              Icons.notifications_none_rounded,
              'الإشعارات',
              () => _selectCourierTab('notifications'),
            ),
            _courierSidebarAction(
              Icons.person_outline_rounded,
              'الملف الشخصي',
              () => _selectCourierTab('profile'),
            ),
            _courierSidebarAction(
              Icons.logout_rounded,
              'تسجيل الخروج',
              () => widget.onLogout(),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final grouped = groupedOrders;
    final newCount = grouped.where((o) {
      final status = '${o['status'] ?? ''}';
      return const {'assigned', 'new', 'pending_admin'}.contains(status);
    }).length;
    final inDeliveryCount = grouped.where((o) {
      final status = '${o['status'] ?? ''}';
      return const {
        'accepted',
        'picked_up',
        'out_for_delivery',
        'out_delivery',
        'processing',
      }.contains(status);
    }).length;
    final today = DateTime.now();
    final deliveredToday = grouped.where((o) {
      if (!isDone(o)) return false;
      final value = o['delivered_at'] ?? o['completed_at'] ?? o['updated_at'];
      final date = DateTime.tryParse('${value ?? ''}')?.toLocal();
      return date != null &&
          date.year == today.year &&
          date.month == today.month &&
          date.day == today.day;
    }).length;
    final profit = grouped
        .where(isDone)
        .fold<num>(0, (sum, o) => sum + number(o['_courier_fee']));
    final desktop = MediaQuery.sizeOf(context).width >= 1020;
    return Scaffold(
      backgroundColor: BusinessBrand.background,
      bottomNavigationBar: desktop ? null : _mobileBar(
        grouped.where((o) => !isClosed(o)).length),
      appBar: desktop ? null : AppBar(
        backgroundColor: Colors.white,
        foregroundColor: BusinessBrand.navy,
        automaticallyImplyLeading: false,
        title: Row(
          children: [
            const BusinessAppMark(size: 37),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'لوحة المندوب',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 20),
                  ),
                  Text(
                    widget.account.name,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              IconButton(
                tooltip: 'الإشعارات',
                onPressed: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => BusinessNotificationsScreen(
                        repository: widget.repository,
                      ),
                    ),
                  );
                  if (mounted) await load();
                },
                icon: const Icon(Icons.notifications_rounded),
              ),
              if (unreadNotifications > 0)
                PositionedDirectional(
                  top: 5,
                  end: 4,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE11D48),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                    child: Text(
                      unreadNotifications > 99 ? '99+' : '$unreadNotifications',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          PopupMenuButton<String>(
            tooltip: 'إعدادات الحساب',
            onSelected: (value) {
              if (value == 'profile') _selectCourierTab('profile');
              if (value == 'finance') _selectCourierTab('finance');
              if (value == 'logout') widget.onLogout();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'profile',
                child: ListTile(
                  leading: Icon(Icons.account_circle_outlined),
                  title: Text('الملف الشخصي'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'finance',
                child: ListTile(
                  leading: Icon(Icons.account_balance_wallet_outlined),
                  title: Text('الحسابات'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'logout',
                child: ListTile(
                  leading: Icon(Icons.logout_rounded),
                  title: Text('تسجيل الخروج'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ],
        // Thin strip in the current section's colours.
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(3),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            height: 3,
            decoration: BoxDecoration(gradient: ident.gradient),
          ),
        ),
      ),
      body: Row(
        children: [
          if (desktop) _courierSidebar(),
          Expanded(child: Theme(
            data: ident.theme(Theme.of(context)),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              layoutBuilder: (current, previous) => Stack(
                alignment: Alignment.topCenter,
                children: [...previous, if (current != null) current],
              ),
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, .025), end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              ),
              child: KeyedSubtree(
                key: ValueKey('courier-tab-$filter'),
                child: RefreshIndicator(
                  onRefresh: load,
                  child: ListView(
                    // Each tab keeps its own scroll position.
                    key: PageStorageKey('courier-scroll-$filter'),
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.symmetric(
                      horizontal: desktop ? 28 : 14,
                      vertical: desktop ? 28 : 16,
                    ),
                    children: [
                      Center(child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1180),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (filter != 'home') ...[
                              _hero(grouped,
                                newCount: newCount,
                                inDelivery: inDeliveryCount,
                                deliveredToday: deliveredToday,
                                earned: profit),
                              const SizedBox(height: 14),
                            ],
                            if (loading)
                              const Padding(
                                padding: EdgeInsets.all(36),
                                child: Center(child: CircularProgressIndicator()),
                              )
                            else if (error != null)
                              Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    children: [
                                      Text(error!, textAlign: TextAlign.center),
                                      const SizedBox(height: 8),
                                      FilledButton.icon(
                                        onPressed: load,
                                        icon: const Icon(Icons.refresh_rounded),
                                        label: const Text('إعادة المحاولة'),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            else if (filter == 'home')
                              _home(
                                grouped,
                                waiting: newCount,
                                onTheWay: inDeliveryCount,
                                deliveredToday: deliveredToday,
                                earned: profit,
                              )
                            else if (filter == 'receipts')
                              _receiptCenter(grouped)
                            else ...[
                              if (filter == 'active') _activeOrdersToolbar(grouped),
                              if (filter == 'completed') _completedOrdersToolbar(),
                              const SizedBox(height: 12),
                              if (visibleOrders.isEmpty)
                                Card(
                                  child: Padding(
                                    padding: const EdgeInsets.all(28),
                                    child: Column(children: [
                                      Icon(ident.icon, size: 40, color: ident.accent),
                                      const SizedBox(height: 8),
                                      const Text(
                                        'لا توجد طلبات مطابقة حالياً',
                                        style: TextStyle(fontWeight: FontWeight.w800),
                                      ),
                                    ]),
                                  ),
                                )
                              else
                                _grid(visibleOrders.map(orderCard).toList()),
                            ],
                          ],
                        ),
                      )),
                    ],
                  ),
                ),
              ),
            ),
          )),
        ],
      ),
    );
  }

  Future<void> _selectCourierTab(String value) async {
    if (value == 'finance') {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => BusinessPartyFinanceScreen(
            repository: widget.repository,
            account: widget.account,
          ),
        ),
      );
      if (mounted) await load();
      return;
    }
    if (value == 'notifications') {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              BusinessNotificationsScreen(repository: widget.repository),
        ),
      );
      if (mounted) await load();
      return;
    }
    if (value == 'profile') {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => CourierProfileScreen(
            repository: widget.repository,
            account: widget.account,
          ),
        ),
      );
      if (mounted) await load();
      return;
    }
    setState(() => filter = value);
  }

  Widget _home(
    List<Map<String, dynamic>> grouped, {
    required int waiting,
    required int onTheWay,
    required int deliveredToday,
    required num earned,
  }) {
    final open = grouped.where((o) => !isClosed(o)).toList()
      ..sort((a, b) {
        final u = CourierFlow.urgency('${a['status']}')
            .compareTo(CourierFlow.urgency('${b['status']}'));
        if (u != 0) return u;
        return areaPriority(a).compareTo(areaPriority(b));
      });
    return CourierHomeView(
      name: widget.account.name,
      availability: availability,
      onAvailability: setAvailability,
      owed: financeSummary.isEmpty
          ? null
          : number(financeSummary['remaining'] ?? financeSummary['debt_total']),
      earned: earned,
      waiting: waiting,
      onTheWay: onTheWay,
      deliveredToday: deliveredToday,
      current: open.take(3).map(orderCard).toList(),
      openCount: open.length,
      onOpenOrders: () => _selectCourierTab('active'),
      onOpenAccount: () => _selectCourierTab('finance'),
      onOpenCompleted: () => _selectCourierTab('completed'),
      onOpenReceipts: () => _selectCourierTab('receipts'),
      onRefresh: load,
    );
  }

  Widget orderCard(Map<String, dynamic> order) {
    final key = '${order['_group_key'] ?? order['id']}';
    final target = CourierNavigationTarget.fromOrder(order);
    final phone = '${order['student_phone'] ?? ''}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: CourierOrderCard(
        key: ValueKey(key),
        order: order,
        busy: busyOrders.contains(key),
        inArea: areaPriority(order) != 1,
        hasLocation: target.hasDestination,
        onStep: (step) => _runStep(order, step),
        onReject: () => reject(order),
        onCall: () => openPhone(phone),
        onWhatsApp: () => openWhatsApp(phone),
        onMap: () => openMap(order),
        onWaze: () => openMap(order, useWaze: true),
        onNote: () => sendNote(order),
        onCopyLocation: () => copyDeliveryCoordinates(order),
        onReceipt: () => printAlinOrderSlipFor(
          context,
          order,
          courierName: widget.account.name,
        ),
      ),
    );
  }

  Future<void> _runStep(Map<String, dynamic> order, CourierStep step) async {
    if (step.finishes) {
      final amount = money(order['_group_total'] ?? order['total']);
      final ok = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('تأكيد التسليم'),
          content: Text(
            'سلّمت الطلب ${order['order_number'] ?? ''} للطالب ${order['student_name'] ?? ''} '
            'واستلمت منه $amount؟\nبعد التأكيد يضاف المبلغ لذمتك للإدارة.',
            style: const TextStyle(height: 1.6),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('لا، بعد'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('نعم، سلّمت'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    await transition(order, step.nextStatus);
  }

  Widget _receiptCenter(List<Map<String, dynamic>> grouped) {
    final completed = grouped.where(isDone).toList();
    final query = receiptSearch.trim().toLowerCase();
    final visible = completed.where((order) {
      if (query.isEmpty) return true;
      final items = (order['_items'] as List? ?? const <dynamic>[])
          .cast<Map<String, dynamic>>();
      final haystack = [
        order['order_number'],
        order['id'],
        order['student_name'],
        order['student_phone'],
        ...items.map(
          (item) => item['title'] ?? item['product_name'] ?? item['item_name'],
        ),
      ].map((value) => '${value ?? ''}'.toLowerCase()).join(' ');
      return haystack.contains(query);
    }).toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= 980;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              onChanged: (value) => setState(() => receiptSearch = value),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search_rounded),
                labelText: 'بحث في الوصولات',
                hintText: 'رقم الوصول أو الطلب أو اسم الطالب أو المادة',
              ),
            ),
            const SizedBox(height: 12),
            if (desktop)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: ident.soft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Row(
                  children: [
                    SizedBox(
                      width: 178,
                      child: Text(
                        'رقم الوصول / الطلب',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF1E2370),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 150,
                      child: Text(
                        'النوع',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF1E2370),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'التاريخ',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF1E2370),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 118,
                      child: Text(
                        'المبلغ',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF1E2370),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 76,
                      child: Text(
                        'الحالة',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF1E2370),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 262,
                      child: Text(
                        'الإجراءات',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF1E2370),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (desktop) const SizedBox(height: 8),
            if (completed.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(28),
                  child: Center(
                    child: Text(
                      'لا توجد وصولات مكتملة بعد',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              )
            else if (visible.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(28),
                  child: Center(
                    child: Text(
                      'لا توجد نتائج مطابقة للبحث',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              )
            else
              ...visible.map(
                (order) => GroupedOrderReceiptListTile(
                  order: order,
                  courierName: widget.account.name,
                  courierView: true,
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _activeOrdersToolbar(List<Map<String, dynamic>> grouped) {
    final filters = <(String, String, IconData, Color)>[
      ('all', 'الكل', Icons.local_shipping_rounded, const Color(0xFF7A2E00)),
      ('new', 'جديد', Icons.fiber_new_rounded, const Color(0xFFE8730C)),
      ('accepted', 'مقبول', Icons.thumb_up_alt_rounded, const Color(0xFF7C3AED)),
      ('picked_up', 'مستلم', Icons.inventory_2_rounded, const Color(0xFF0088FF)),
      ('delivery', 'بالطريق', Icons.two_wheeler_rounded, BusinessBrand.teal),
    ];

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: ident.accent.withValues(alpha: .18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            onChanged: (value) => setState(() => orderSearch = value),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search_rounded),
              labelText: 'بحث في طلبات التوصيل',
              hintText: 'رقم الطلب، الطالب، الهاتف، المنطقة أو المادة',
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: filters.map((item) {
                final selected = orderStageFilter == item.$1;
                final count = item.$1 == 'all'
                    ? grouped.where((o) => !isClosed(o)).length
                    : _stageCount(grouped, item.$1);
                return Padding(
                  padding: const EdgeInsetsDirectional.only(end: 7),
                  child: ChoiceChip(
                    selected: selected,
                    onSelected: (_) =>
                        setState(() => orderStageFilter = item.$1),
                    showCheckmark: false,
                    avatar: Icon(item.$3, size: 17,
                      color: selected ? Colors.white : item.$4),
                    label: Text('${item.$2}  $count'),
                    selectedColor: item.$4,
                    backgroundColor: item.$4.withValues(alpha: .07),
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : item.$4,
                      fontWeight: FontWeight.w900,
                    ),
                    side: BorderSide(
                      color: item.$4.withValues(alpha: selected ? 1 : .18),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _completedOrdersToolbar() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: ident.accent.withValues(alpha: .18)),
      ),
      child: TextField(
        onChanged: (value) => setState(() => orderSearch = value),
        decoration: const InputDecoration(
          prefixIcon: Icon(Icons.search_rounded),
          labelText: 'بحث في الطلبات المكتملة',
          hintText: 'رقم الطلب، الطالب، الهاتف، المنطقة أو المادة',
        ),
      ),
    );
  }

}
