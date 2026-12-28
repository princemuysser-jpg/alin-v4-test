import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/business_order_chime.dart';
import '../core/supplier_stops.dart';
import '../data/business_supplier_repository.dart';
import '../data/business_repository.dart';
import '../core/business_dashboard_insights.dart';
import '../core/business_format.dart';
import '../core/business_order_flow.dart';
import '../core/business_order_list.dart';
import '../core/business_notification_signal.dart';
import '../data/business_finance_repository.dart';
import '../data/business_notification_repository.dart';
import '../models/business_account.dart';
import '../widgets/business_role_navigation.dart';
import '../widgets/business_brand.dart';
import '../widgets/content_identity.dart';
import '../widgets/business_app_mark.dart';
import '../core/business_finance_parties.dart';
import '../widgets/admin_accounts_view.dart';
import '../widgets/admin_finance_view.dart';
import '../widgets/admin_home_view.dart';
import '../widgets/app_users_stats.dart';
import '../widgets/admin_order_panel.dart';
import '../widgets/alin_slip_print.dart';
import '../widgets/admin_orders_view.dart';
import '../widgets/admin_store_view.dart';
import '../widgets/courier_picker_dialog.dart';
import '../widgets/settlement_dialog.dart';
import '../widgets/grouped_order_receipt_card.dart';
import 'business_order_details_screen.dart';
import 'admin_booklets_screen.dart';
import 'admin_finance_v2_screen.dart';
import 'admin_suppliers_screen.dart';
import 'admin_party_statement_screen.dart';
import 'admin_store_management_screen.dart';
import 'business_notifications_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  final BusinessRepository repository;
  final BusinessAccount account;
  final Future<void> Function() onLogout;

  const AdminDashboardScreen({
    super.key,
    required this.repository,
    required this.account,
    required this.onLogout,
  });

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int index = 0;
  bool loading = true;
  String? error;
  Map<String, dynamic> summary = {};
  List<Map<String, dynamic>> orders = [];
  List<Map<String, dynamic>> accounts = [];
  List<Map<String, dynamic>> couriers = [];
  List<Map<String, dynamic>> booklets = [];
  List<Map<String, dynamic>> products = [];
  List<Map<String, dynamic>> settlements = [];

  /// Official balances. Null means the service did not answer.
  Map<String, dynamic>? financeOverview;
  String orderFilter = 'active';
  String cancelReasonFilter = 'all';
  String orderSearch = '';
  String orderDateFilter = 'all';
  String orderSort = 'newest';
  String? selectedOrderKey;
  bool orderBusy = false;

  /// Official balance per party, keyed by [BusinessFinanceParties.keyOf].
  /// Loaded when the finance or accounts section is opened.
  Map<String, Map<String, dynamic>> partyBalances = {};
  List<Map<String, dynamic>> bookSuppliers = [];
  bool balancesLoading = false;
  int balancesMissing = 0;
  String? settlingKey;
  int _dataStamp = 0;
  int _balancesStamp = -1;

  /// Bumped whenever orders change, so a pushed order page stays current.
  final ValueNotifier<int> orderRevision = ValueNotifier<int>(0);
  final TextEditingController orderSearchController = TextEditingController();
  String receiptFilter = 'all';
  String receiptSearch = '';
  final TextEditingController receiptSearchController = TextEditingController();
  int unreadNotifications = 0;
  int pendingProposals = 0;
  Timer? _notificationTimer;
  bool _notificationBusy = false;

  @override
  void initState() {
    super.initState();
    load();
    refreshUnreadNotifications();
    BusinessNotificationSignal.revision.addListener(_notificationReceived);
    _notificationTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      unawaited(refreshUnreadNotifications());
    });
  }

  void _notificationReceived() {
    unawaited(refreshUnreadNotifications());
    // Orders may change when a push arrives. Preserve the user's current
    // tab, search and filters while updating the order snapshot.
    unawaited(_refreshOrdersFromNotification());
  }

  Future<void> _refreshOrdersFromNotification() async {
    if (!mounted || loading) return;
    try {
      final updated = await widget.repository.adminOrders();
      await widget.repository.attachSupplierInfo(updated);
      if (mounted) _touchOrders(() => orders = updated);
    } catch (_) {}
  }

  @override
  void dispose() {
    _notificationTimer?.cancel();
    BusinessNotificationSignal.revision.removeListener(_notificationReceived);
    orderSearchController.dispose();
    orderRevision.dispose();
    receiptSearchController.dispose();
    super.dispose();
  }

  Future<void> load({bool quiet = false}) async {
    if (!mounted) return;
    if (!quiet) {
      setState(() {
        loading = true;
        error = null;
      });
    }
    try {
      final values = await Future.wait<Object?>([
        widget.repository.dashboardSummary(widget.account),
        widget.repository.adminOrders(),
        widget.repository.adminAccounts(),
        widget.repository.adminCouriers(),
        widget.repository.adminBooklets(),
        widget.repository.adminProducts(),
        widget.repository.adminSettlements(),
        _loadFinanceOverview(),
      ]);
      final nextOrders = (values[1] as List).cast<Map<String, dynamic>>();
      await widget.repository.attachSupplierInfo(nextOrders);
      if (!mounted) return;
      setState(() {
        summary = Map<String, dynamic>.from(values[0] as Map);
        orders = nextOrders;
        accounts = (values[2] as List).cast<Map<String, dynamic>>();
        couriers = (values[3] as List).cast<Map<String, dynamic>>();
        booklets = (values[4] as List).cast<Map<String, dynamic>>();
        products = (values[5] as List).cast<Map<String, dynamic>>();
        settlements = (values[6] as List).cast<Map<String, dynamic>>();
        financeOverview = values[7] as Map<String, dynamic>?;
        _dataStamp++;
      });
      orderRevision.value++;
      unawaited(_loadProposalCount());
    } catch (e) {
      if (!mounted) return;
      if (quiet) {
        _snack('تعذر تحديث البيانات. اسحب للتحديث');
      } else {
        setState(() => error = businessErrorText(e));
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _loadProposalCount() async {
    if (widget.account.role != 'admin') return;
    try {
      final rows = await widget.repository.adminSupplierProposals();
      if (mounted && rows.length != pendingProposals) {
        setState(() => pendingProposals = rows.length);
      }
    } catch (_) {
      // Before database step 042.
    }
  }

  Future<Map<String, dynamic>?> _loadFinanceOverview() async {
    try {
      return await widget.repository.adminFinanceOverviewV2();
    } catch (_) {
      // The rest of the dashboard stays usable; the home shows "غير متوفر".
      return null;
    }
  }

  Future<void> refreshUnreadNotifications() async {
    if (!mounted || _notificationBusy) return;
    _notificationBusy = true;
    try {
      final value = await widget.repository.businessNotificationUnreadCount();
      BusinessOrderChime.unread(value);
      if (!mounted) return;
      setState(() => unreadNotifications = value);
    } catch (_) {
      // Keep the dashboard usable even if the unread-count RPC is unavailable.
    } finally {
      _notificationBusy = false;
    }
  }

  Future<void> _refreshAll() async {
    await load();
    await refreshUnreadNotifications();
  }

  Future<void> _openNotifications() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            BusinessNotificationsScreen(repository: widget.repository),
      ),
    );
    await refreshUnreadNotifications();
  }

  num number(dynamic value) => num.tryParse('$value') ?? 0;
  String money(dynamic value) => BusinessFormat.money(value);

  bool isClosed(Map<String, dynamic> o) {
    final items = (o['_items'] as List?)?.cast<Map<String, dynamic>>() ?? [o];
    return items.every(
      (row) => [
        'completed',
        'delivered',
        'cancelled',
        'rejected',
      ].contains('${row['status']}'),
    );
  }

  String checkoutKey(Map<String, dynamic> o) {
    final group = '${o['checkout_group_id'] ?? ''}'.trim();
    if (group.isNotEmpty) return 'group:$group';
    final request = '${o['checkout_request_key'] ?? ''}'.trim();
    if (request.isNotEmpty) return 'request:$request';
    return 'single:${o['id'] ?? o['order_number']}';
  }

  List<Map<String, dynamic>> groupOrders(List<Map<String, dynamic>> source) {
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final row in source) {
      groups.putIfAbsent(checkoutKey(row), () => []).add(row);
    }
    final result = <Map<String, dynamic>>[];
    for (final entry in groups.entries) {
      final items = entry.value;
      final anchor = items.firstWhere(
        (row) =>
            number(row['delivery_fee']) > 0 || number(row['courier_fee']) > 0,
        orElse: () => items.first,
      );
      final statuses = items.map((row) => '${row['status']}').toSet();
      result.add({
        ...anchor,
        '_checkout_key': entry.key,
        '_items': items,
        '_item_count': items.length,
        '_qty_count': items.fold<num>(
          0,
          (sum, row) =>
              sum + (number(row['qty']) <= 0 ? 1 : number(row['qty'])),
        ),
        'total': items.fold<num>(0, (sum, row) => sum + number(row['total'])),
        'delivery_fee': items.fold<num>(
          0,
          (sum, row) => sum + number(row['delivery_fee']),
        ),
        'courier_fee': items.fold<num>(
          0,
          (sum, row) =>
              sum +
              number(
                row['courier_fee'] ??
                    row['courier_profit'] ??
                    row['delegate_profit'],
              ),
        ),
        '_mixed_status': statuses.length > 1,
        '_cancellation_reason': items
            .map((row) => '${row['cancellation_reason'] ?? ''}'.trim())
            .firstWhere((reason) => reason.isNotEmpty, orElse: () => ''),
      });
    }
    result.sort(
      (a, b) => '${b['created_at'] ?? b['updated_at'] ?? ''}'.compareTo(
        '${a['created_at'] ?? a['updated_at'] ?? ''}',
      ),
    );
    return result;
  }

  bool isDeliveryOrder(Map<String, dynamic> order) {
    final fulfillment = '${order['fulfillment_type']}'.toLowerCase();
    final deliveryType = '${order['delivery_type']}'.toLowerCase();
    return fulfillment == 'home_delivery' ||
        fulfillment == 'courier' ||
        fulfillment == 'delivery' ||
        deliveryType == 'courier';
  }

  List<Map<String, dynamic>> get groupedOrders => groupOrders(orders);

  Widget build(BuildContext context) {
    if ((index == 2 || index == 3) &&
        !loading &&
        error == null &&
        !balancesLoading &&
        _balancesStamp != _dataStamp) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadBalances());
    }
    final pages = [
      _home(),
      _orders(),
      _accounts(),
      _finance(),
      _catalog(),
      _receipts(),
    ];
    final width = MediaQuery.sizeOf(context).width;
    final desktop = width >= 900;

    final content = Scaffold(
      drawer: desktop
          ? null
          : BusinessRoleNavigationDrawer(
              repository: widget.repository,
              account: widget.account,
              onLogout: widget.onLogout,
              adminSection: index,
              onAdminSectionChanged: (value) {
                if (!mounted) return;
                setState(() => index = value);
              },
            ),
      appBar: AppBar(
        automaticallyImplyLeading: !desktop,
        toolbarHeight: 72,
        backgroundColor: Colors.white,
        foregroundColor: BusinessBrand.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 16,
        shape: const Border(bottom: BorderSide(color: BusinessBrand.border)),
        title: Row(
          children: [
            if (desktop) ...[
              const BusinessAppMark(size: 36),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.account.role == 'accountant'
                        ? 'مركز الحسابات'
                        : 'لوحة تحكم منصة الين',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      color: BusinessBrand.ink,
                    ),
                  ),
                  Text(
                    widget.account.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: BusinessBrand.muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'الإشعارات',
            onPressed: _openNotifications,
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(Icons.notifications_none_rounded),
                if (unreadNotifications > 0)
                  PositionedDirectional(
                    top: -7,
                    start: -8,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        color: BusinessBrand.danger,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        unreadNotifications > 99 ? '99+' : '$unreadNotifications',
                        style: const TextStyle(
                          color: Colors.white, fontSize: 9,
                          fontWeight: FontWeight.w900, height: 1,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'تحديث البيانات',
            onPressed: _refreshAll,
            icon: const Icon(Icons.refresh_rounded),
          ),
          if (!desktop)
            PopupMenuButton<String>(
              tooltip: 'خيارات الحساب',
              onSelected: (value) {
                if (value == 'logout') widget.onLogout();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'logout', child: Text('تسجيل الخروج')),
              ],
            ),
          const SizedBox(width: 8),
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
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(error!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: load,
                      child: const Text('إعادة المحاولة'),
                    ),
                  ],
                ),
              ),
            )
          : Theme(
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
                      begin: const Offset(0, .02), end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                child: KeyedSubtree(
                  key: ValueKey('admin-section-$index'),
                  child: RefreshIndicator(onRefresh: load, child: pages[index]),
                ),
              ),
            ),
      bottomNavigationBar: desktop ? null : _phoneNavigation(),
    );

    if (!desktop) return content;

    return Scaffold(
      body: Row(
        textDirection: TextDirection.rtl,
        children: [
          AdminDesktopNavigationSidebar(
            repository: widget.repository,
            account: widget.account,
            selectedSection: index,
            onSectionChanged: (value) {
              if (!mounted) return;
              setState(() => index = value);
            },
            onLogout: widget.onLogout,
          ),
          Expanded(child: content),
        ],
      ),
    );
  }

  void _openOrders(String filter) => setState(() {
    orderFilter = filter;
    orderSearch = '';
    orderSearchController.clear();
    orderDateFilter = 'all';
    cancelReasonFilter = 'all';
    index = 1;
  });

  Future<void> _openPage(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    if (mounted) await load();
  }

  void _openFinanceCenter() =>
      _openPage(AdminFinanceV2Screen(repository: widget.repository));

  num? _financeValue(List<String> keys) {
    final source = financeOverview;
    if (source == null || !source.containsKey(keys.first)) return null;
    return keys.fold<num>(0, (sum, key) => sum + number(source[key]));
  }

  static String _countLabel(int count, String one, String two, String many) =>
      count == 1 ? one : count == 2 ? two : '$count $many';

  List<AdminHomeTask> _homeTasks(
    List<Map<String, dynamic>> grouped,
    DateTime now,
  ) {
    final isAdmin = widget.account.role == 'admin';
    final waiting = BusinessDashboardInsights.waitingForCourier(grouped);
    final rejected = BusinessDashboardInsights.recentlyRejected(
      grouped,
      now: now,
    );
    final stale = BusinessDashboardInsights.staleReady(grouped, now: now);
    final review = BusinessDashboardInsights.bookletsToReview(booklets);
    final low = BusinessDashboardInsights.lowStock(products);
    final cash = _financeValue(const ['collector_remaining']) ?? 0;

    final missing = grouped
        .where((o) => SupplierStop.anyUnavailable(BusinessOrderList.items(o)))
        .toList();

    return [
      if (missing.isNotEmpty)
        AdminHomeTask(
          icon: Icons.phone_in_talk_rounded,
          accent: BusinessBrand.danger,
          title: _countLabel(
            missing.length,
            'طلب واحد بيه مادة ما موجودة عند المورّد',
            'طلبين بيها مواد ما موجودة عند المورّد',
            'طلبات بيها مواد ما موجودة عند المورّد',
          ),
          detail: 'اتصل بالطالب قبل ما يتحرك المندوب',
          action: 'شوفها',
          onTap: () => _openOrderPage(missing.first),
        ),
      if (waiting.isNotEmpty)
        AdminHomeTask(
          icon: Icons.delivery_dining_rounded,
          accent: BusinessBrand.warning,
          title: _countLabel(
            waiting.length,
            'طلب واحد ينتظر مندوب',
            'طلبين تنتظر مندوب',
            'طلبات تنتظر مندوب',
          ),
          detail: waiting.length == 1
              ? '${waiting.first['student_name'] ?? ''}، ${waiting.first['delivery_area'] ?? ''}'
              : 'عيّن المندوب حتى يبدي التوصيل',
          action: waiting.length == 1 ? 'عيّن' : 'شوفها',
          onTap: waiting.length == 1
              ? () => _assignCourier(waiting.first)
              : () => _openOrders('new'),
        ),
      if (rejected.isNotEmpty)
        AdminHomeTask(
          icon: Icons.report_problem_outlined,
          accent: BusinessBrand.danger,
          title: _countLabel(
            rejected.length,
            'طلب واحد انرفض',
            'طلبين انرفضت',
            'طلبات انرفضت',
          ),
          detail: 'بآخر 3 أيام. شوف السبب وحوّله لمندوب ثاني',
          action: 'شوفها',
          onTap: rejected.length == 1
              ? () => _openOrderPage(rejected.first)
              : () => _openOrders('rejected'),
        ),
      if (pendingProposals > 0)
        AdminHomeTask(
          icon: Icons.add_business_rounded,
          accent: const Color(0xFF5E7A12),
          title: _countLabel(
            pendingProposals,
            'مادة جديدة من مورّد',
            'مادتين جديدة من الموردين',
            'مواد جديدة من الموردين',
          ),
          detail: 'راجعها ووافق حتى تطلع بالمتجر',
          action: 'راجعها',
          onTap: () => _openPage(
            AdminStoreManagementScreen(repository: widget.repository),
          ),
        ),
      if (cash > 0)
        AdminHomeTask(
          icon: Icons.payments_outlined,
          accent: const Color(0xFF12958D),
          title: '${money(cash)} لازم تستلمها',
          detail: 'عند المندوبين والمكتبات',
          action: 'استلم',
          onTap: () => setState(() => index = 3),
        ),
      if (stale.isNotEmpty)
        AdminHomeTask(
          icon: Icons.schedule_rounded,
          accent: const Color(0xFF3F78C9),
          title: _countLabel(
            stale.length,
            'طلب جاهز وما انستلم',
            'طلبين جاهزة وما انستلمت',
            'طلبات جاهزة وما انستلمت',
          ),
          detail: 'صارلها يومين أو أكثر بدون حركة',
          action: 'شوفها',
          onTap: stale.length == 1
              ? () => _openOrderPage(stale.first)
              : () => _openOrders('ready'),
        ),
      if (isAdmin && review.isNotEmpty)
        AdminHomeTask(
          icon: Icons.menu_book_rounded,
          accent: const Color(0xFF66788C),
          title: _countLabel(
            review.length,
            'ملزمة تنتظر المراجعة',
            'ملزمتين تنتظر المراجعة',
            'ملازم تنتظر المراجعة',
          ),
          detail: '${review.first['title'] ?? 'ملزمة'}',
          action: 'راجع',
          onTap: _openBooklets,
        ),
      if (isAdmin && low.isNotEmpty)
        AdminHomeTask(
          icon: Icons.inventory_2_outlined,
          accent: BusinessBrand.warning,
          title: _countLabel(
            low.length,
            'منتج قرّب يخلص',
            'منتجين قرّبت تخلص',
            'منتجات قرّبت تخلص',
          ),
          detail: low
              .take(2)
              .map((row) => '${row['name'] ?? row['title'] ?? 'منتج'}')
              .join('، '),
          action: 'شوفها',
          onTap: () => _openPage(
            AdminStoreManagementScreen(repository: widget.repository),
          ),
        ),
    ];
  }

  Widget _home() {
    final now = DateTime.now();
    final grouped = groupedOrders;
    return AdminHomeView(
      now: now,
      tasks: _homeTasks(grouped, now),
      groupedOrders: grouped,
      weekProfit: BusinessDashboardInsights.weekPlatformProfit(
        orders,
        today: now,
      ),
      salesByDay: BusinessDashboardInsights.deliveredSalesByDay(
        orders,
        today: now,
      ),
      totalSales: summary.containsKey('total_sales')
          ? number(summary['total_sales'])
          : null,
      owedToPlatform: _financeValue(const ['collector_remaining']),
      owedByPlatform: _financeValue(
        const ['teacher_remaining', 'book_supplier_pending'],
      ),
      onOpenOrders: _openOrders,
      onOpenOrder: _openOrderPage,
      onOpenFinance: () => setState(() => index = 3),
      statusLabel: _status,
      appUsers: widget.account.role == 'admin'
          ? AppUsersCard(repository: widget.repository, refresh: _dataStamp)
          : null,
    );
  }

  static const _phoneSections = [0, 1, 3, 4, 2];

  static ContentSection sectionOf(int index) => switch (index) {
    1 => ContentSection.orders,
    2 => ContentSection.accounts,
    3 => ContentSection.financeSummary,
    4 => ContentSection.overview,
    5 => ContentSection.receipts,
    _ => ContentSection.adminHome,
  };

  ContentIdentity get ident => ContentIdentity.of(sectionOf(index));

  Widget _phoneNavigation() {
    // Receipts belong to orders in the phone bar.
    final section = index == 5 ? 1 : index;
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
      height: 66,
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.black26,
      elevation: 6,
      indicatorColor: id.soft,
      animationDuration: const Duration(milliseconds: 350),
      selectedIndex: _phoneSections.indexOf(section),
      onDestinationSelected: (value) =>
          setState(() => index = _phoneSections[value]),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home_rounded),
          label: 'الرئيسية',
        ),
        NavigationDestination(
          icon: Icon(Icons.receipt_long_outlined),
          selectedIcon: Icon(Icons.receipt_long_rounded),
          label: 'الطلبات',
        ),
        NavigationDestination(
          icon: Icon(Icons.account_balance_wallet_outlined),
          selectedIcon: Icon(Icons.account_balance_wallet_rounded),
          label: 'المالية',
        ),
        NavigationDestination(
          icon: Icon(Icons.storefront_outlined),
          selectedIcon: Icon(Icons.storefront_rounded),
          label: 'المتجر',
        ),
        NavigationDestination(
          icon: Icon(Icons.groups_outlined),
          selectedIcon: Icon(Icons.groups_rounded),
          label: 'الحسابات',
        ),
      ],
      ),
    );
  }

  Map<String, dynamic>? _orderByKey(String key) {
    for (final order in groupedOrders) {
      if ('${order['_checkout_key']}' == key) return order;
    }
    return null;
  }

  String _placeOf(Map<String, dynamic> order) {
    if (isDeliveryOrder(order)) {
      final area = '${order['delivery_area'] ?? ''}'.trim();
      return area.isEmpty ? 'توصيل' : area;
    }
    final id = '${order['library_id'] ?? order['pickup_library_id'] ?? ''}'.trim();
    return id.isEmpty ? 'استلام من مكتبة' : _accountName(id);
  }

  Widget _orderPanel(Map<String, dynamic> order) {
    final courier = BusinessOrderFlow.courierId(order);
    final library =
        '${order['library_id'] ?? order['pickup_library_id'] ?? ''}'.trim();
    return AdminOrderPanel(
      order: order,
      courierName: courier.isEmpty ? '' : _courierName(courier),
      libraryName: library.isEmpty ? '' : _accountName(library),
      busy: orderBusy,
      statusLabel: _status,
      onStep: (step) => _runOrderStep(order, step),
      onChangeCourier: () => _assignCourier(order),
      onChangeStatus: () => _changeOrderStatus(order),
      onCancel: () => _cancelOrder(order),
      onDetails: () => _openOrderDetails(order),
      onCall: () => _openExternal(
        'tel:${'${order['student_phone'] ?? ''}'.replaceAll(RegExp('[^0-9+]'), '')}',
      ),
      onMap: () => _openExternal('${order['delivery_location_url'] ?? ''}'),
      onPrint: () => printAlinOrderSlipFor(
        context,
        order,
        courierName: courier.isEmpty ? '' : _courierName(courier),
      ),
    );
  }

  Future<void> _openExternal(String value) async {
    final uri = Uri.tryParse(value.trim());
    if (uri == null || !const {'tel', 'https'}.contains(uri.scheme)) {
      _snack('الرابط غير صالح');
      return;
    }
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      _snack('تعذر الفتح على هذا الجهاز');
    }
  }

  /// Phone view of one order. It follows the live data after every action.
  Future<void> _openOrderPage(Map<String, dynamic> order) async {
    final key = checkoutKey(order);
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ValueListenableBuilder<int>(
          valueListenable: orderRevision,
          builder: (_, _, _) => Scaffold(
            backgroundColor: BusinessBrand.runtimeBackground,
            appBar: AppBar(
              backgroundColor: Colors.white,
              foregroundColor: BusinessBrand.ink,
              title: const Text('الطلب'),
              shape: const Border(
                bottom: BorderSide(color: BusinessBrand.border),
              ),
            ),
            body: ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: Material(
                      color: BusinessBrand.runtimeCard,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: BusinessBrand.border),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: _orderPanel(_orderByKey(key) ?? order),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _touchOrders(VoidCallback change) {
    if (!mounted) return;
    setState(change);
    orderRevision.value++;
  }

  /// Runs one order action at a time, then refreshes without a blank screen.
  Future<void> _orderAction(
    Future<void> Function() action,
    String success, {
    String? actionLabel,
    VoidCallback? onAction,
  }) async {
    if (orderBusy) return;
    _touchOrders(() => orderBusy = true);
    try {
      await action();
      _snack(success, actionLabel: actionLabel, onAction: onAction);
    } catch (e) {
      _snack(businessErrorText(e));
    }
    await load(quiet: true);
    _touchOrders(() => orderBusy = false);
  }

  Future<void> _runOrderStep(
    Map<String, dynamic> order,
    OrderNextStep step,
  ) async {
    switch (step.action) {
      case OrderAction.assignCourier:
        return _assignCourier(order);
      case OrderAction.reassignCourier:
        return _assignCourier(order, rejected: true);
      case OrderAction.complete:
        final confirmed = await _confirmDelivered(order);
        if (!confirmed) return;
      case OrderAction.startPreparing:
      case OrderAction.markReady:
      case OrderAction.handToCourier:
      case OrderAction.startDelivery:
        break;
    }
    await _orderAction(
      () => widget.repository.adminTransitionOrder(
        '${order['id']}',
        step.target!,
      ),
      'صار: ${_status(step.target!)}',
    );
  }

  Future<bool> _confirmDelivered(Map<String, dynamic> order) async {
    final delivery = isDeliveryOrder(order);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تأكيد التسليم'),
        content: Text(
          'الطالب ${order['student_name'] ?? ''} استلم الطلب، '
          '${delivery ? 'والمندوب' : 'والمكتبة'} استلم منه ${money(order['total'])}.\n\n'
          'بعد التأكيد تنحسب الأرباح وما يرجع الطلب مفتوح.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('رجوع'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('نعم، تم التسليم'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Widget _orders() {
    final grouped = groupedOrders;
    List<Map<String, dynamic>> select(String filter, {String reason = 'all'}) =>
        BusinessOrderList.select(
          grouped,
          filter: filter,
          query: orderSearch,
          cancellationReasonFilter: reason,
          dateFilter: orderDateFilter,
          sort: orderSort,
        );
    final reasons = grouped
        .where((o) => BusinessOrderList.allStatus(
          o, const {'cancelled', 'canceled', 'rejected'}))
        .map(BusinessOrderList.cancellationReason)
        .where((reason) => reason.isNotEmpty)
        .toSet().toList()..sort();
    final reason = cancelReasonFilter == '__without_reason__' ||
            reasons.contains(cancelReasonFilter)
        ? cancelReasonFilter
        : 'all';

    return AdminOrdersView(
      orders: select(orderFilter, reason: reason),
      openCount: grouped.where((o) => !BusinessOrderList.isClosed(o)).length,
      countFor: (filter) => select(filter).length,
      filter: orderFilter,
      dateFilter: orderDateFilter,
      sort: orderSort,
      cancelReason: reason,
      cancelReasons: reasons,
      searchController: orderSearchController,
      selectedKey: selectedOrderKey,
      busy: orderBusy,
      statusLabel: _status,
      placeOf: _placeOf,
      onFilter: (value) => setState(() => orderFilter = value),
      onSearch: (value) => setState(() => orderSearch = value),
      onDate: (value) => setState(() => orderDateFilter = value),
      onSort: (value) => setState(() => orderSort = value),
      onCancelReason: (value) => setState(() => cancelReasonFilter = value),
      onReceipts: () => setState(() => index = 5),
      onClear: () => setState(() {
        orderSearch = '';
        orderSearchController.clear();
        orderDateFilter = 'all';
        orderSort = 'newest';
        cancelReasonFilter = 'all';
      }),
      onSelect: (order, {required wide}) {
        if (wide) {
          setState(() => selectedOrderKey = checkoutKey(order));
        } else {
          _openOrderPage(order);
        }
      },
      onStep: _runOrderStep,
      panelBuilder: _orderPanel,
    );
  }

  Future<void> _openOrderDetails(Map<String, dynamic> order) async {
    final items =
        ((order['_items'] as List?) ?? const <dynamic>[])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
    final id = '${items.isNotEmpty ? items.first['id'] : order['id']}';
    if (id.trim().isEmpty || id == 'null') return;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BusinessOrderDetailsScreen(
          repository: widget.repository,
          orderId: id,
        ),
      ),
    );
  }

  Widget _receipts() {
    final completed = groupedOrders.where((order) {
      final items =
          ((order['_items'] as List?) ?? const <dynamic>[])
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
      final source = items.isEmpty ? <Map<String, dynamic>>[order] : items;
      return source.isNotEmpty &&
          source.every(
            (row) => const {
              'completed',
              'delivered',
              'done',
            }.contains('${row['status']}'),
          );
    }).toList();

    bool isDelivery(Map<String, dynamic> order) => isDeliveryOrder(order);

    Iterable<Map<String, dynamic>> filtered = completed;
    if (receiptFilter == 'delivery') {
      filtered = filtered.where(isDelivery);
    } else if (receiptFilter == 'pickup') {
      filtered = filtered.where((order) => !isDelivery(order));
    }

    final query = receiptSearch.trim().toLowerCase();
    if (query.isNotEmpty) {
      filtered = filtered.where((order) {
        final items =
            ((order['_items'] as List?) ?? const <dynamic>[])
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
          ...items.map((e) => '${e['title'] ?? ''}'),
        ].join(' ').toLowerCase();
        return searchable.contains(query);
      });
    }

    final visibleReceipts = filtered.toList();
    final totalSales = visibleReceipts.fold<num>(
      0,
      (sum, order) => sum + number(order['total']),
    );
    final totalDelivery = visibleReceipts.fold<num>(
      0,
      (sum, order) => sum + number(order['delivery_fee']),
    );
    final deliveryCount = completed.where(isDelivery).length;
    final pickupCount = completed.length - deliveryCount;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 28),
      children: [
        ContentHero(
          section: ContentSection.receipts,
          tagline: 'وصولات الطلبات المكتملة: ${BusinessFormat.grouped(deliveryCount)} توصيل و${BusinessFormat.grouped(pickupCount)} استلام',
          stats: [
            ContentStat('عدد الوصولات', BusinessFormat.grouped(visibleReceipts.length)),
            ContentStat('إجمالي المبيعات', money(totalSales)),
            ContentStat('أجور التوصيل', money(totalDelivery)),
          ],
        ),
        const SizedBox(height: 13),
        TextField(
          controller: receiptSearchController,
          onChanged: (value) => setState(() => receiptSearch = value),
          decoration: InputDecoration(
            hintText: 'ابحث برقم الطلب، الطالب، الهاتف، المنطقة أو المادة',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: receiptSearch.isEmpty
                ? null
                : IconButton(
                    onPressed: () {
                      receiptSearchController.clear();
                      setState(() => receiptSearch = '');
                    },
                    icon: const Icon(Icons.close_rounded),
                  ),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Color(0xFFE3EAF1)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Color(0xFFE3EAF1)),
            ),
          ),
        ),
        const SizedBox(height: 11),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _receiptFilterChip(
                'الكل',
                'all',
                completed.length,
                const Color(0xFF1E2370),
                Icons.receipt_long_rounded,
              ),
              _receiptFilterChip(
                'توصيل مندوب',
                'delivery',
                deliveryCount,
                const Color(0xFF0088FF),
                Icons.local_shipping_rounded,
              ),
              _receiptFilterChip(
                'استلام مكتبة',
                'pickup',
                pickupCount,
                const Color(0xFF16A34A),
                Icons.storefront_rounded,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (visibleReceipts.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFE3EAF1)),
            ),
            child: const Column(
              children: [
                Icon(
                  Icons.receipt_long_outlined,
                  size: 42,
                  color: Color(0xFF98A2B3),
                ),
                SizedBox(height: 10),
                Text(
                  'لا توجد وصولات مطابقة',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF143B68),
                  ),
                ),
              ],
            ),
          )
        else
          ...visibleReceipts.map(
            (order) => GroupedOrderReceiptCard(
              order: order,
              courierName: _courierName(
                '${order['courier_id'] ?? order['delegate_id'] ?? ''}',
              ),
            ),
          ),
      ],
    );
  }

  Widget _receiptFilterChip(
    String label,
    String value,
    int count,
    Color accent,
    IconData icon,
  ) {
    final selected = receiptFilter == value;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: ChoiceChip(
        selected: selected,
        showCheckmark: false,
        avatar: Icon(icon, size: 18, color: selected ? Colors.white : accent),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        onSelected: (_) => setState(() => receiptFilter = value),
        label: Text('$label  $count', maxLines: 1, softWrap: false),
        labelStyle: TextStyle(
          color: selected ? Colors.white : accent,
          fontWeight: FontWeight.w900,
        ),
        selectedColor: accent,
        backgroundColor: accent.withValues(alpha: .07),
        side: BorderSide(color: accent.withValues(alpha: selected ? 1 : .20)),
      ),
    );
  }

  String _courierName(String id) {
    for (final courier in couriers) {
      if ('${courier['id']}' == id) return '${courier['name'] ?? id}';
    }
    return id;
  }

  Future<T?> _maybe<T>(Future<T> future) async {
    try {
      return await future;
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadBalances() async {
    if (!mounted || balancesLoading || _balancesStamp == _dataStamp) return;
    final stamp = _dataStamp;
    final parties = BusinessFinanceParties.fromAccounts(accounts);
    setState(() => balancesLoading = true);
    final found = <String, Map<String, dynamic>>{};
    var missing = 0;
    // A few at a time so a large account list does not flood the server.
    for (var i = 0; i < parties.length; i += 6) {
      final chunk = parties.skip(i).take(6).toList();
      final results = await Future.wait(
        chunk.map(
          (party) => _maybe(
            widget.repository.financePartySummaryV2(
              role: party.financeRole,
              partyId: party.id,
            ),
          ),
        ),
      );
      if (!mounted) return;
      for (var j = 0; j < chunk.length; j++) {
        final result = results[j];
        if (result == null) {
          missing++;
        } else {
          found[chunk[j].key] = result;
        }
      }
    }
    final suppliers = await _maybe(
      widget.repository.adminBookSupplierBalancesV2(),
    );
    if (!mounted) return;
    setState(() {
      partyBalances = found;
      balancesMissing = missing;
      if (suppliers != null) bookSuppliers = suppliers;
      balancesLoading = false;
      _balancesStamp = stamp;
    });
  }

  /// Refreshes money figures after a receipt without reloading everything.
  Future<void> _refreshMoney({FinanceParty? party, bool suppliers = false}) async {
    final results = await Future.wait<Object?>([
      _loadFinanceOverview(),
      _maybe(widget.repository.adminSettlements()),
      party == null
          ? Future<Object?>.value()
          : _maybe(
              widget.repository.financePartySummaryV2(
                role: party.financeRole,
                partyId: party.id,
              ),
            ),
      suppliers
          ? _maybe(widget.repository.adminBookSupplierBalancesV2())
          : Future<Object?>.value(),
    ]);
    if (!mounted) return;
    setState(() {
      final overview = results[0] as Map<String, dynamic>?;
      if (overview != null) financeOverview = overview;
      final receipts = results[1] as List<Map<String, dynamic>>?;
      if (receipts != null) settlements = receipts;
      final summary = results[2] as Map<String, dynamic>?;
      if (party != null && summary != null) {
        partyBalances = {...partyBalances, party.key: summary};
      }
      final supplierRows = results[3] as List<Map<String, dynamic>>?;
      if (supplierRows != null) bookSuppliers = supplierRows;
    });
  }

  Future<void> _settleParty(FinanceBalance row) async {
    final party = row.party;
    final input = await showSettlementDialog(
      context,
      name: party.name,
      direction: party.direction,
      remaining: row.remaining,
    );
    if (input == null || !mounted) return;
    setState(() => settlingKey = party.key);
    try {
      final result = await widget.repository.adminRecordSettlementV2(
        role: party.financeRole,
        partyId: party.id,
        amount: input.amount,
        method: input.method,
        note: input.note,
      );
      _snack('تم تثبيت السند ${result['receipt_number'] ?? ''}');
      await _refreshMoney(party: party);
    } catch (e) {
      _snack(businessErrorText(e));
    } finally {
      if (mounted) setState(() => settlingKey = null);
    }
  }

  Future<void> _settleSupplier(Map<String, dynamic> supplier) async {
    final name = '${supplier['supplier_name'] ?? 'مطبعة'}';
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تسديد توريد الكتب'),
        content: Text(
          'راح يتسجل تسديد كل مستحقات توريد الكتب إلى $name: '
          '${BusinessFormat.money(supplier['pending_amount'])}.',
          style: const TextStyle(height: 1.6),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('ثبّت الدفع'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => settlingKey = 'supplier:${supplier['supplier_key']}');
    try {
      await widget.repository.adminSettleBookSupplier(
        supplierKey: '${supplier['supplier_key']}',
      );
      _snack('تم تسديد مستحقات توريد الكتب');
      await _refreshMoney(suppliers: true);
    } catch (e) {
      _snack(businessErrorText(e));
    } finally {
      if (mounted) setState(() => settlingKey = null);
    }
  }

  void _openStatement(Map<String, dynamic> account) => _openPage(
    '${account['role']}' == 'supplier'
        ? AdminSuppliersScreen(repository: widget.repository, focusId: '${account['id']}')
        : AdminPartyStatementScreen(repository: widget.repository, account: account),
  );

  Widget _finance() {
    final parties = BusinessFinanceParties.fromAccounts(accounts);
    return AdminFinanceView(
      overview: financeOverview,
      toYou: BusinessFinanceParties.open(
        parties,
        partyBalances,
        MoneyDirection.toYou,
      ),
      byYou: BusinessFinanceParties.open(
        parties,
        partyBalances,
        MoneyDirection.byYou,
      ),
      suppliers: BusinessFinanceParties.openSuppliers(bookSuppliers),
      balancesLoading: balancesLoading || _balancesStamp < 0,
      balancesMissing: balancesMissing,
      receipts: settlements,
      receiptParty: (receipt) => _accountName('${receipt['party_id'] ?? ''}'),
      busyKey: settlingKey,
      onSettle: _settleParty,
      onSettleSupplier: _settleSupplier,
      onOpenStatement: (party) => _openStatement(party.account),
      onOpenReceipts: () => setState(() => index = 5),
      onOpenDetails: _openFinanceCenter,
      onRetryBalances: () {
        _balancesStamp = -1;
        _loadBalances();
      },
    );
  }

  Widget _accounts() => AdminAccountsView(
    accounts: accounts,
    balances: partyBalances,
    balancesLoading: balancesLoading || _balancesStamp < 0,
    onCreate: _createAccount,
    onEdit: _editAccount,
    onOpenStatement: _openStatement,
  );

  String _teacherName(String id) {
    if (id.isEmpty) return '';
    for (final account in accounts) {
      if ('${account['id']}' == id) return '${account['name'] ?? ''}';
    }
    return '';
  }

  Widget _catalog() => AdminStoreView(
    booklets: booklets,
    products: products,
    lowStock: BusinessDashboardInsights.lowStock(products),
    copiesSold: BusinessFinanceParties.bookletCopiesSold(
      orders,
      BusinessOrderList.deliveredStatuses,
    ),
    teacherName: _teacherName,
    onAddBooklet: () => _openBooklets(create: true),
    onManageBooklets: _openBooklets,
    onManageProducts: () => _openPage(
      AdminStoreManagementScreen(repository: widget.repository),
    ),
    onManageCategories: () => _openPage(
      AdminStoreManagementScreen(
        repository: widget.repository,
        initialTab: StoreManagementTab.categories,
      ),
    ),
    onManageBanners: () => _openPage(
      AdminStoreManagementScreen(
        repository: widget.repository,
        initialTab: StoreManagementTab.banners,
      ),
    ),
  );

  String _accountName(String id) {
    for (final account in accounts) {
      if ('${account['id']}' == id) return '${account['name'] ?? id}';
    }
    return id;
  }

  Future<void> _openBooklets({bool create = false}) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AdminBookletsScreen(
          repository: widget.repository, openCreate: create,
        ),
      ),
    );
    if (mounted) await _refreshBooklets();
  }

  Future<void> _refreshBooklets() async {
    try {
      final updated = await widget.repository.adminBooklets();
      if (mounted) setState(() => booklets = updated);
    } catch (_) {
      // Other dashboard sections continue working if refresh is unavailable.
    }
  }

  Future<void> _assignCourier(
    Map<String, dynamic> order, {
    bool rejected = false,
  }) async {
    if (!isDeliveryOrder(order)) {
      _snack('طلبات المكتبة تذهب مباشرة إلى المكتبة المختارة ولا تحتاج تعيين');
      return;
    }
    final current = BusinessOrderFlow.courierId(order);
    final open = groupedOrders.where((o) => !BusinessOrderList.isClosed(o));
    final choices = [
      for (final courier in couriers)
        if ('${courier['status']}' == 'active')
          CourierChoice(
            id: '${courier['id']}',
            name: '${courier['name'] ?? 'مندوب'}',
            available: '${courier['availability'] ?? 'available'}' == 'available',
            coversArea: BusinessOrderFlow.coversArea(courier, order),
            openOrders: open
                .where((o) =>
                    BusinessOrderFlow.courierId(o) == '${courier['id']}')
                .length,
            isCurrent: '${courier['id']}' == current,
          ),
    ];
    if (choices.isEmpty) {
      _snack('لا يوجد مندوب فعّال حالياً');
      return;
    }
    final chosen = await showDialog<String>(
      context: context,
      builder: (_) => CourierPickerDialog(
        title: rejected ? 'حوّل الطلب لمندوب ثاني' : 'اختار المندوب',
        subtitle: _placeOf(order),
        choices: choices,
        rejected: rejected,
      ),
    );
    if (chosen == null) return;
    await _orderAction(
      () => rejected
          ? widget.repository.adminReassignRejectedOrder(
              '${order['id']}',
              courierId: chosen,
            )
          : widget.repository.adminAssignOrder(
              '${order['id']}',
              courierId: chosen,
            ),
      rejected ? 'تحوّل الطلب للمندوب الجديد' : 'تم تعيين المندوب',
      // The courier takes the order with its slip, so offer it right away.
      actionLabel: 'اطبع الوصل',
      onAction: () {
        if (!mounted) return;
        printAlinOrderSlipFor(context, order, courierName: _courierName(chosen));
      },
    );
  }

  Future<String?> _askCancellationReason() async {
    final controller = TextEditingController();
    String reason = '';
    const suggestions = [
      'طلب الطالب الإلغاء',
      'تعذر التواصل مع الطالب',
      'العنوان أو البيانات غير مكتملة',
      'المادة غير متوفرة',
      'خطأ في الطلب',
    ];

    final result = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setLocal) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.cancel_rounded, color: Color(0xFFC1123F)),
              SizedBox(width: 8),
              Text('سبب إلغاء الطلب'),
            ],
          ),
          content: SingleChildScrollView(
            child: SizedBox(
              width: 440,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'لا يمكن إلغاء الطلب بدون تسجيل السبب. سيظهر السبب في الطلب وسجل الحركة.',
                    style: TextStyle(
                      color: Color(0xFF667085),
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: suggestions
                        .map(
                          (item) => ActionChip(
                            label: Text(item),
                            onPressed: () {
                              controller.text = item;
                              controller.selection = TextSelection.collapsed(
                                offset: controller.text.length,
                              );
                              setLocal(() => reason = item);
                            },
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: controller,
                    autofocus: true,
                    minLines: 2,
                    maxLines: 4,
                    maxLength: 250,
                    onChanged: (value) =>
                        setLocal(() => reason = value.trim()),
                    decoration: const InputDecoration(
                      labelText: 'سبب الإلغاء *',
                      hintText: 'اكتب سبب واضح لإلغاء الطلب',
                      prefixIcon: Icon(Icons.edit_note_rounded),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('رجوع'),
            ),
            FilledButton.icon(
              onPressed: reason.trim().isEmpty
                  ? null
                  : () => Navigator.pop(dialogContext, reason.trim()),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFC1123F),
              ),
              icon: const Icon(Icons.cancel_rounded),
              label: const Text('تأكيد الإلغاء'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> _cancelOrder(Map<String, dynamic> order) async {
    final reason = await _askCancellationReason();
    if (reason == null || reason.trim().isEmpty) return;
    await _orderAction(
      () => widget.repository.adminTransitionOrder(
        '${order['id']}',
        'cancelled',
        reason: reason.trim(),
      ),
      'تم إلغاء الطلب وتسجيل السبب',
    );
  }

  Future<void> _changeOrderStatus(Map<String, dynamic> order) async {
    const statuses = ['processing', 'ready', 'completed'];
    String value = BusinessOrderFlow.leadStatus(order);
    if (!statuses.contains(value)) value = 'processing';
    final selected = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تغيير حالة الطلب'),
        content: StatefulBuilder(
          builder: (context, setLocal) => DropdownButtonFormField<String>(
            initialValue: value,
            items: statuses
                .map((e) => DropdownMenuItem(value: e, child: Text(_status(e))))
                .toList(),
            onChanged: (v) {
              if (v != null) setLocal(() => value = v);
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, value),
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );
    if (selected == null) return;
    if (selected == 'completed' && !await _confirmDelivered(order)) return;
    await _orderAction(
      () => widget.repository.adminTransitionOrder('${order['id']}', selected),
      'تم تحديث الطلب',
    );
  }

  Future<void> _createAccount() async {
    final result = await _accountDialog();
    if (result == null) return;
    try {
      await widget.repository.adminCreateAccount(result);
      await load();
      _snack('تم إنشاء الحساب');
    } catch (e) {
      _snack('$e'.replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _editAccount(Map<String, dynamic> account) async {
    final result = await _accountDialog(existing: account);
    if (result == null) return;
    try {
      await widget.repository.adminUpdateAccount('${account['id']}', result,
          currentRole: '${account['role']}');
      await load();
      _snack('تم تحديث الحساب');
    } catch (e) {
      _snack('$e'.replaceFirst('Exception: ', ''));
    }
  }

  Future<Map<String, dynamic>?> _accountDialog({
    Map<String, dynamic>? existing,
  }) async {
    final name = TextEditingController(text: '${existing?['name'] ?? ''}');
    final username = TextEditingController(
      text: '${existing?['username'] ?? ''}',
    );
    final password = TextEditingController();
    final phone = TextEditingController(text: '${existing?['phone'] ?? ''}');
    final area = TextEditingController(text: '${existing?['area'] ?? ''}');
    String role = '${existing?['role'] ?? 'teacher'}';
    if (![
      'teacher',
      'library',
      'courier',
      'printer',
      'supplier',
      'accountant',
    ].contains(role))
      role = 'teacher';
    String status = '${existing?['status'] ?? 'active'}';
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text(existing == null ? 'إضافة حساب' : 'تعديل الحساب'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'الاسم'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: username,
                  decoration: const InputDecoration(labelText: 'اسم الدخول'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: password,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: existing == null
                        ? 'كلمة المرور'
                        : 'كلمة مرور جديدة (اختياري)',
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: role,
                  decoration: const InputDecoration(labelText: 'نوع الحساب'),
                  items: const [
                    DropdownMenuItem(value: 'teacher', child: Text('مدرس')),
                    DropdownMenuItem(value: 'library', child: Text('مكتبة')),
                    DropdownMenuItem(value: 'courier', child: Text('مندوب')),
                    DropdownMenuItem(value: 'printer', child: Text('مطبعة')),
                    DropdownMenuItem(value: 'supplier', child: Text('مورّد قرطاسية')),
                    DropdownMenuItem(
                      value: 'accountant',
                      child: Text('حسابات'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setLocal(() => role = v);
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: phone,
                  decoration: const InputDecoration(labelText: 'الهاتف'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: area,
                  decoration: const InputDecoration(labelText: 'المنطقة'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: status,
                  decoration: const InputDecoration(labelText: 'الحالة'),
                  items: const [
                    DropdownMenuItem(value: 'active', child: Text('فعال')),
                    DropdownMenuItem(
                      value: 'inactive',
                      child: Text('غير فعال'),
                    ),
                    DropdownMenuItem(value: 'pending', child: Text('معلق')),
                  ],
                  onChanged: (v) {
                    if (v != null) setLocal(() => status = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () {
                final map = <String, dynamic>{
                  'name': name.text.trim(),
                  'username': username.text.trim(),
                  'role': role,
                  'phone': phone.text.trim(),
                  'area': area.text.trim(),
                  'status': status,
                };
                if (password.text.isNotEmpty) map['password'] = password.text;
                Navigator.pop(context, map);
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    username.dispose();
    password.dispose();
    phone.dispose();
    area.dispose();
    return result;
  }

  void _snack(String text, {String? actionLabel, VoidCallback? onAction}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        duration: Duration(seconds: onAction == null ? 4 : 8),
        action: actionLabel == null || onAction == null
            ? null
            : SnackBarAction(label: actionLabel, onPressed: onAction),
      ),
    );
  }

  static String _status(String s) => switch (s) {
    'new' => 'جديد',
    'pending' || 'pending_admin' => 'قيد الانتظار',
    'assigned' => 'معيّن',
    'accepted' => 'مقبول',
    'processing' || 'printing' => 'قيد التجهيز',
    'ready' => 'جاهز',
    'picked_up' => 'تم الاستلام',
    'out_for_delivery' => 'قيد التوصيل',
    'completed' || 'delivered' => 'مكتمل',
    'cancelled' => 'ملغي',
    'rejected' => 'مرفوض',
    _ => s,
  };
}
