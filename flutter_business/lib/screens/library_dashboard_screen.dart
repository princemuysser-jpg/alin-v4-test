import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/business_format.dart';
import '../core/library_flow.dart';
import '../core/library_tools.dart';
import '../widgets/alin_slip_print.dart';
import '../data/business_finance_repository.dart';
import '../data/business_repository.dart';
import '../data/library_print_repository.dart';
import '../models/business_account.dart';
import '../widgets/admin_ui.dart';
import '../widgets/business_brand.dart';
import '../widgets/business_role_navigation.dart';
import '../widgets/business_app_mark.dart';
import '../widgets/content_identity.dart';
import '../widgets/library_order_card.dart';
import '../widgets/alin_receipt_template.dart';
import 'business_notifications_screen.dart';
import 'business_party_finance_screen.dart';
import 'library_booklet_preview_screen.dart';
import 'printer_booklet_finance_screen.dart';
import 'printer_dashboard_screen.dart';
import 'printer_settings_screen.dart';

class LibraryDashboardScreen extends StatefulWidget {
  final BusinessRepository repository;
  final BusinessAccount account;
  final Future<void> Function() onLogout;

  const LibraryDashboardScreen({
    super.key,
    required this.repository,
    required this.account,
    required this.onLogout,
  });

  @override
  State<LibraryDashboardScreen> createState() => _LibraryDashboardScreenState();
}

class _LibraryDashboardScreenState extends State<LibraryDashboardScreen> {
  List<Map<String, dynamic>> orders = [];
  List<Map<String, dynamic>> settlements = [];
  Map<String, dynamic> profile = {};

  /// Official balance, or null when it could not be read.
  Map<String, dynamic>? finance;
  bool loading = true;
  String? error;
  String filter = 'work';
  String tab = 'home';
  String search = '';
  bool printListOpen = false;
  final searchController = TextEditingController();

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }
  final Set<String> busyOrders = {};

  bool get isPrinter => widget.account.role == 'printer';
  String get placeLabel => isPrinter ? 'المطبعة' : 'المكتبة';
  String get dashboardTitle =>
      isPrinter ? 'نظام الملازم - المطبعة' : 'لوحة المكتبة';
  String get profitLabel =>
      isPrinter ? 'ربح المطبعة من الملازم' : 'أرباح المكتبة';
  String get noteLabel => isPrinter ? 'ملاحظة المطبعة' : 'ملاحظة المكتبة';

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
  }

  num number(dynamic value) => num.tryParse('$value') ?? 0;
  String money(dynamic value) => BusinessFormat.money(value);

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final values = await Future.wait([
        widget.repository.libraryOrders(widget.account.id),
        widget.repository.libraryProfile(widget.account.id),
        widget.repository.librarySettlements(widget.account.id),
      ]);
      Map<String, dynamic>? summary;
      try {
        summary = await widget.repository.financePartySummaryV2(
          role: isPrinter ? 'printer' : 'library',
          partyId: widget.account.id,
        );
      } catch (_) {
        // Orders stay usable even if the balance cannot be read.
      }
      if (!mounted) return;
      setState(() {
        finance = summary;
        orders = values[0] as List<Map<String, dynamic>>;
        profile = values[1] as Map<String, dynamic>;
        settlements = values[2] as List<Map<String, dynamic>>;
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

  List<Map<String, dynamic>> get visibleOrders {
    final found = orders.where((o) => LibraryTools.matches(o, search));
    if (filter == 'ready') {
      return found.where((o) => '${o['status']}' == 'ready').toList();
    }
    if (filter == 'completed') return found.where(isDone).toList();
    if (filter == 'all') return found.toList();
    return found
        .where((o) => !isClosed(o) && '${o['status']}' != 'ready')
        .toList();
  }


  Future<void> setOpen(bool value) async {
    try {
      await widget.repository.librarySetOpen(value);
      await load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            value
                ? 'تم فتح $placeLabel لاستقبال طلبات الملازم'
                : 'تم غلق $placeLabel وإيقاف الطلبات الجديدة',
          ),
        ),
      );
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
    if (busyOrders.contains(id)) return;
    setState(() => busyOrders.add(id));
    try {
      await widget.repository.libraryTransition(id, status, reason: reason);
      await load();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('تم تحديث الطلب')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e'.replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => busyOrders.remove(id));
    }
  }

  Future<String?> askReason() async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('سبب الإلغاء'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: const InputDecoration(hintText: 'اكتب سبب الإلغاء'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('رجوع'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> cancel(Map<String, dynamic> order) async {
    final reason = await askReason();
    if (reason == null || reason.length < 2) return;
    await transition(order, 'cancelled', reason: reason);
  }

  Future<void> saveLibraryNote(Map<String, dynamic> order) async {
    final controller = TextEditingController(
      text: '${order['library_note'] ?? ''}',
    );
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(noteLabel),
        content: TextField(
          controller: controller,
          maxLines: 4,
          maxLength: 1000,
          decoration: const InputDecoration(
            hintText: 'اكتب ملاحظة خاصة بهذا الطلب',
          ),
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
    if (result == null || result.length < 2) return;

    final id = '${order['id']}';
    if (busyOrders.contains(id)) return;
    setState(() => busyOrders.add(id));
    try {
      await widget.repository.librarySetOrderNote(id, result);
      await load();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('تم حفظ $noteLabel')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e'.replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => busyOrders.remove(id));
    }
  }

  Future<void> openBookletPreview(Map<String, dynamic> order) async {
    final status = '${order['status']}';
    if (!['processing', 'printing', 'ready'].contains(status)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ابدأ تجهيز الطلب أولاً حتى تتاح المعاينة والطباعة'),
        ),
      );
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LibraryBookletPreviewScreen(
          repository: widget.repository,
          order: order,
        ),
      ),
    );
    await load();
  }

  static const tabs = ['home', 'work', 'ready', 'completed'];

  static ContentSection sectionOf(String tab) => switch (tab) {
    'work' => ContentSection.libraryWork,
    'ready' => ContentSection.libraryReady,
    'completed' => ContentSection.libraryDone,
    _ => ContentSection.libraryHome,
  };

  ContentIdentity get ident => ContentIdentity.of(sectionOf(tab));

  void selectTab(String value) {
    if (!mounted) return;
    setState(() {
      tab = value;
      if (value == 'work' || value == 'ready') filter = value;
      if (value == 'completed' && filter != 'all') filter = 'completed';
    });
  }

  String get _firstName {
    final first = widget.account.name.trim().split(RegExp(r'\s+')).first;
    return first.isEmpty ? widget.account.name : first;
  }

  /// Pages reached from the menu: the account and, for a printer, its own screens.
  List<(String, IconData, Widget Function())> get _routes => [
    if (isPrinter) ...[
      ('حساب الملازم', Icons.auto_stories_rounded,
        () => PrinterBookletFinanceScreen(repository: widget.repository, account: widget.account)),
      ('حساب الكتب', Icons.menu_book_rounded,
        () => PrinterDashboardScreen(repository: widget.repository, account: widget.account, onLogout: widget.onLogout)),
      ('إعدادات المطبعة', Icons.settings_rounded,
        () => PrinterSettingsScreen(repository: widget.repository, account: widget.account, onLogout: widget.onLogout)),
    ] else
      ('الحساب المالي', Icons.account_balance_wallet_rounded,
        () => BusinessPartyFinanceScreen(repository: widget.repository, account: widget.account)),
    ('الإشعارات', Icons.notifications_rounded,
      () => BusinessNotificationsScreen(repository: widget.repository)),
  ];

  void _open(Widget Function() page) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => page()));

  @override
  Widget build(BuildContext context) {
    final isOpen =
        profile['is_open'] != false &&
        '${profile['open_status'] ?? 'open'}' != 'closed';
    final preparing = orders
        .where((o) => !isClosed(o) && '${o['status']}' != 'ready')
        .length;
    final ready = orders.where((o) => '${o['status']}' == 'ready').length;
    final newCount = orders.where((o) => LibraryFlow.stage(o) == 0).length;
    final preparingOnly = orders.where((o) => LibraryFlow.stage(o) == 1).length;
    final today = DateTime.now();
    final deliveredToday = orders.where((o) {
      if (!isDone(o)) return false;
      final raw = o['delivered_at'] ?? o['completed_at'] ?? o['updated_at'];
      final d = DateTime.tryParse('${raw ?? ''}')?.toLocal();
      return d != null &&
          d.year == today.year &&
          d.month == today.month &&
          d.day == today.day;
    }).length;
    final profit = orders
        .where(isDone)
        .fold<num>(0, (sum, o) => sum + number(o['library_profit']));
    final settled = settlements
        .where(
          (s) => [
            'received',
            'paid',
            'settled',
          ].contains('${s['status']}'.toLowerCase()),
        )
        .fold<num>(0, (sum, s) => sum + number(s['amount']));
    final completedCount = orders.where(isDone).length;

    return LayoutBuilder(builder: (context, pageConstraints) {
      final pageWidth = pageConstraints.maxWidth;
      final desktop = pageWidth >= 980;
      final tablet = pageWidth >= 650;
      final horizontalPadding = desktop ? 28.0 : tablet ? 20.0 : 12.0;

      final body = Theme(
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
            key: ValueKey('library-tab-$tab'),
            child: RefreshIndicator(
              onRefresh: load,
              child: ListView(
                // Each tab keeps its own scroll position.
                key: PageStorageKey('library-scroll-$tab'),
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding, desktop ? 28 : 16, horizontalPadding, 40),
                children: [
                  Center(child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1180),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: tab == 'home'
                          ? _homeBody(
                              isOpen: isOpen,
                              newCount: newCount,
                              preparing: preparingOnly,
                              ready: ready,
                              openWork: preparing,
                              deliveredToday: deliveredToday,
                              profit: profit,
                              settled: settled,
                              wide: desktop,
                            )
                          : _listBody(
                              preparing: preparing,
                              newCount: newCount,
                              preparingOnly: preparingOnly,
                              ready: ready,
                              completed: completedCount,
                              deliveredToday: deliveredToday,
                              profit: profit,
                            ),
                    ),
                  )),
                ],
              ),
            ),
          ),
        ),
      );

      if (desktop) {
        return Scaffold(
          body: Row(children: [_sidebar(preparing: preparing, ready: ready), Expanded(child: body)]),
        );
      }
      return Scaffold(
        drawer: BusinessRoleNavigationDrawer(
          repository: widget.repository,
          account: widget.account,
          onLogout: widget.onLogout,
        ),
        appBar: AppBar(
          // Printers open this page from their main screen, so give them a way back.
          leading: Navigator.of(context).canPop() ? const BackButton() : null,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                dashboardTitle,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
              ),
              Text(
                widget.account.name,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w400),
              ),
            ],
          ),
          actions: [
            IconButton(onPressed: load, icon: const Icon(Icons.refresh_rounded)),
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'logout') widget.onLogout();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'logout', child: Text('تسجيل الخروج')),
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
        bottomNavigationBar: _mobileBar(preparing: preparing, ready: ready),
        body: body,
      );
    });
  }

  Widget _mobileBar({required int preparing, required int ready}) {
    final id = ident;
    Widget badge(int n, IconData icon) => Badge(
      isLabelVisible: n > 0,
      label: Text('$n'),
      backgroundColor: ContentIdentity.alinOrange,
      child: Icon(icon),
    );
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
        selectedIndex: tabs.indexOf(tab),
        onDestinationSelected: (i) => selectTab(tabs[i]),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard_rounded), label: 'الرئيسية'),
          NavigationDestination(icon: badge(preparing, Icons.print_outlined),
            selectedIcon: const Icon(Icons.print_rounded), label: 'للتجهيز'),
          NavigationDestination(icon: badge(ready, Icons.inventory_2_outlined),
            selectedIcon: const Icon(Icons.inventory_2_rounded), label: 'جاهزة'),
          const NavigationDestination(icon: Icon(Icons.task_alt_outlined),
            selectedIcon: Icon(Icons.task_alt_rounded), label: 'المسلّمة'),
        ],
      ),
    );
  }

  Widget _sidebar({required int preparing, required int ready}) => Container(
    width: 252,
    decoration: const BoxDecoration(gradient: BusinessBrand.heroGradient),
    child: SafeArea(child: Padding(
      padding: const EdgeInsets.fromLTRB(15, 22, 15, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(child: ListView(padding: EdgeInsets.zero, children: [
          Row(children: [
            const BusinessAppMark(size: 47),
            const SizedBox(width: 12),
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('منصة الين', style: TextStyle(
                  fontWeight: FontWeight.w900, color: Colors.white, fontSize: 19)),
                Text(isPrinter ? 'بوابة المطبعة' : 'بوابة المكتبة',
                  style: const TextStyle(color: Color(0xFFF5D9A8), fontSize: 12)),
              ],
            )),
          ]),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .09),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: .1)),
            ),
            child: Row(children: [
              CircleAvatar(
                backgroundColor: ContentIdentity.of(ContentSection.libraryHome).accent,
                child: Icon(isPrinter ? Icons.print_rounded : Icons.local_library_rounded,
                  color: Colors.white),
              ),
              const SizedBox(width: 9),
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.account.name, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                  Text(isPrinter ? 'حساب المطبعة' : 'حساب المكتبة',
                    style: const TextStyle(color: Colors.white70, fontSize: 11)),
                ],
              )),
            ]),
          ),
          const SizedBox(height: 25),
          const Padding(
            padding: EdgeInsetsDirectional.only(start: 9, bottom: 10),
            child: Text('مساحة العمل', style: TextStyle(
              color: Color(0xFFA5BCCD), fontSize: 11, fontWeight: FontWeight.w800)),
          ),
          if (Navigator.of(context).canPop())
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: TextButton.icon(
                onPressed: () => Navigator.of(context).maybePop(),
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                icon: const Icon(Icons.arrow_forward_rounded),
                label: const Text('رجوع'),
              ),
            ),
          _sideTab('home', 'الرئيسية'),
          _sideTab('work', 'للتجهيز', badge: preparing),
          _sideTab('ready', 'جاهزة للتسليم', badge: ready),
          _sideTab('completed', 'المسلّمة'),
          const SizedBox(height: 18),
          const Padding(
            padding: EdgeInsetsDirectional.only(start: 9, bottom: 8),
            child: Text('الحساب', style: TextStyle(
              color: Color(0xFFA5BCCD), fontSize: 11, fontWeight: FontWeight.w800)),
          ),
          for (final (title, icon, page) in _routes)
            ListTile(
              dense: true,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              leading: Icon(icon, color: Colors.white70, size: 20),
              title: Text(title, style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w700)),
              onTap: () => _open(page),
            ),
        ])),
        OutlinedButton.icon(
          onPressed: widget.onLogout,
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: BorderSide(color: Colors.white.withValues(alpha: .3)),
          ),
          icon: const Icon(Icons.logout_rounded),
          label: const Text('تسجيل الخروج'),
        ),
      ]),
    )),
  );

  Widget _sideTab(String value, String label, {int badge = 0}) {
    final selected = tab == value;
    final id = ContentIdentity.of(sectionOf(value));
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: selected ? Colors.white.withValues(alpha: .16) : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: () => selectTab(value),
          borderRadius: BorderRadius.circular(14),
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
              Expanded(child: Text(label, style: TextStyle(
                color: Colors.white,
                fontWeight: selected ? FontWeight.w900 : FontWeight.w700))),
              if (badge > 0)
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

  List<Widget> _status() => [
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
      ),
  ];

  /// Two columns of cards on wide screens, one on phones.
  Widget _grid(List<Widget> cards) => LayoutBuilder(builder: (context, box) {
    if (box.maxWidth < 860 || cards.length < 2) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: cards);
    }
    final w = (box.maxWidth - 12) / 2;
    return Wrap(spacing: 12, children: [
      for (final c in cards) SizedBox(width: w, child: c),
    ]);
  });

  Widget _empty(String text) => Card(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(children: [
        Icon(ident.icon, size: 40, color: ident.accent),
        const SizedBox(height: 8),
        Text(text, textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w800)),
      ]),
    ),
  );

  List<Widget> _listBody({
    required int preparing,
    required int newCount,
    required int preparingOnly,
    required int ready,
    required int completed,
    required int deliveredToday,
    required num profit,
  }) {
    String n(num v) => loading ? '…' : BusinessFormat.grouped(v);
    final hero = switch (tab) {
      'work' => ContentHero(
        section: ContentSection.libraryWork,
        tagline: 'الطلبات الجديدة واللي بالطباعة والتجهيز',
        stats: [
          ContentStat('للتجهيز', n(preparing)),
          ContentStat('جديدة', n(newCount)),
          ContentStat('قيد التجهيز', n(preparingOnly)),
        ],
        onRefresh: load,
      ),
      'ready' => ContentHero(
        section: ContentSection.libraryReady,
        tagline: 'طلبات خلصت وتنتظر الطالب يستلمها',
        stats: [
          ContentStat('جاهزة', n(ready)),
          ContentStat('سلّمت اليوم', n(deliveredToday)),
        ],
        onRefresh: load,
      ),
      _ => ContentHero(
        section: ContentSection.libraryDone,
        tagline: 'الطلبات اللي سلّمتها للطلاب',
        stats: [
          ContentStat('المسلّمة', n(completed)),
          ContentStat('سلّمت اليوم', n(deliveredToday)),
          ContentStat(profitLabel, loading ? '…' : money(profit)),
        ],
        onRefresh: load,
      ),
    };
    final status = _status();
    return [
      hero,
      const SizedBox(height: 14),
      _searchBox(),
      if (tab == 'work' && search.isEmpty) _printListPanel(),
      if (tab == 'completed') ...[
        Wrap(spacing: 8, children: [
          for (final (value, label) in const [('completed', 'المسلّمة'), ('all', 'كل الطلبات')])
            ChoiceChip(
              showCheckmark: false,
              label: Text(label),
              selected: filter == value,
              onSelected: (_) => setState(() => filter = value),
            ),
        ]),
        const SizedBox(height: 12),
      ],
      if (status.isNotEmpty) ...status
      else if (visibleOrders.isEmpty)
        _empty('لا توجد طلبات في هذا القسم')
      else
        _grid(visibleOrders.map(orderCard).toList()),
    ];
  }

  List<Widget> _homeBody({
    required bool isOpen,
    required int newCount,
    required int preparing,
    required int ready,
    required int openWork,
    required int deliveredToday,
    required num profit,
    required num settled,
    required bool wide,
  }) {
    final gap = wide ? 18.0 : 14.0;
    String n(num v) => loading ? '…' : BusinessFormat.grouped(v);
    final owed = finance == null
        ? null
        : number(finance!['remaining'] ?? finance!['debt_total']);
    final now = DateTime.now();
    final forgotten = orders
        .where((o) => (LibraryTools.waitingDays(o, now) ?? 0) >= 2)
        .length;
    final searching = search.trim().isNotEmpty;
    final work = searching
        ? orders.where((o) => LibraryTools.matches(o, search)).toList()
        : orders.where((o) => !isClosed(o)).take(wide ? 4 : 3).toList();
    final shortcuts = [
      ContentShortcut(section: ContentSection.libraryWork, label: 'للتجهيز',
        hint: 'جديدة وبالطباعة', onTap: () => selectTab('work')),
      ContentShortcut(section: ContentSection.libraryReady, label: 'جاهزة',
        hint: 'تنتظر الطالب', onTap: () => selectTab('ready')),
      ContentShortcut(section: ContentSection.libraryDone, label: 'المسلّمة',
        hint: 'اللي سلّمتها', onTap: () => selectTab('completed')),
      ContentShortcut(section: ContentSection.financeSummary, label: 'حساباتي',
        hint: 'الذمة والتسويات', onTap: () => _open(_routes.first.$3)),
    ];
    final perRow = wide ? 4 : 2;
    return [
      ContentHero(
        section: ContentSection.libraryHome,
        title: 'هلا ${isPrinter ? _firstName : widget.account.name}',
        tagline: isPrinter
            ? 'طلبات الطباعة والتسليم وحساب المطبعة'
            : 'طلبات الاستلام والتجهيز وحساب المكتبة',
        stats: [
          ContentStat('جديدة', n(newCount), onTap: () => selectTab('work')),
          ContentStat('جاهزة', n(ready), onTap: () => selectTab('ready')),
          ContentStat('سلّمت اليوم', n(deliveredToday),
            onTap: () => selectTab('completed')),
        ],
        onRefresh: load,
      ),
      SizedBox(height: gap),
      Material(
        color: isOpen ? const Color(0xFFE7F7EE) : const Color(0xFFFDECEC),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: isOpen
            ? const Color(0xFF16A34A).withValues(alpha: .3)
            : const Color(0xFFDC2626).withValues(alpha: .3)),
        ),
        clipBehavior: Clip.antiAlias,
        child: SwitchListTile(
          value: isOpen,
          onChanged: setOpen,
          secondary: Icon(
            isOpen ? Icons.storefront_rounded : Icons.store_mall_directory_outlined,
            color: isOpen ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
          ),
          title: Text(
            isOpen ? '$placeLabel مفتوحة' : '$placeLabel مسدودة',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          subtitle: Text(
            isOpen
                ? 'تستقبل طلبات جديدة'
                : 'ما تنرسل إلها طلبات جديدة لحد ما تفتحها',
          ),
        ),
      ),
      SizedBox(height: gap),
      AdminUi.panel(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(profitLabel, style: const TextStyle(fontWeight: FontWeight.w700)),
                    AdminUi.amount(profit, size: 21, color: AdminUi.tealText),
                    const Text('من الطلبات المسلّمة', style: TextStyle(
                      fontSize: 12.5, color: BusinessBrand.muted)),
                  ],
                ),
              ),
              Container(
                width: 1,
                height: 54,
                margin: const EdgeInsets.symmetric(horizontal: 12),
                color: BusinessBrand.border,
              ),
              Expanded(
                child: owed == null
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('سلّمت للإدارة', style: TextStyle(fontWeight: FontWeight.w700)),
                          AdminUi.amount(settled, size: 21),
                          const Text('مجموع السندات', style: TextStyle(
                            fontSize: 12.5, color: BusinessBrand.muted)),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('بذمتك للإدارة', style: TextStyle(fontWeight: FontWeight.w700)),
                          AdminUi.amount(owed, size: 21, color: AdminUi.redText),
                          const Text('فلوس استلمتها وبعدك ما سلمتها',
                            maxLines: 2, overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, color: BusinessBrand.muted)),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
      SizedBox(height: gap),
      _todayPanel(LibraryTools.today(orders, DateTime.now())),
      if (forgotten > 0) ...[
        SizedBox(height: gap),
        _waitingBanner(forgotten),
      ],
      SizedBox(height: gap),
      for (var i = 0; i < shortcuts.length; i += perRow) ...[
        if (i > 0) const SizedBox(height: 10),
        Row(children: [
          for (var j = 0; j < perRow; j++) ...[
            if (j > 0) const SizedBox(width: 10),
            Expanded(child: i + j < shortcuts.length ? shortcuts[i + j] : const SizedBox()),
          ],
        ]),
      ],
      SizedBox(height: gap),
      _searchBox(),
      Row(children: [
        Icon(searching ? Icons.search_rounded : Icons.bolt_rounded,
          color: ContentIdentity.of(ContentSection.libraryWork).accent),
        const SizedBox(width: 5),
        Expanded(child: Text(searching ? 'نتائج البحث (${work.length})' : 'شغلك هسه', style: TextStyle(
          fontSize: 18, fontWeight: FontWeight.w900,
          color: ContentIdentity.of(ContentSection.libraryHome).deep))),
        TextButton(
          onPressed: () => selectTab('work'),
          child: Text('كل الطلبات ($openWork)'),
        ),
      ]),
      const SizedBox(height: 8),
      ..._status(),
      if (!loading && error == null)
        if (work.isEmpty)
          _empty(searching ? 'ما لكيت طلب بهالبحث' : 'ماكو طلبات عليك هسه')
        else
          _grid(work.map(orderCard).toList()),
      SizedBox(height: gap),
      Row(children: [
        Icon(Icons.receipt_long_rounded,
          color: ContentIdentity.of(ContentSection.financeSummary).accent),
        const SizedBox(width: 6),
        const Expanded(child: Text('آخر التسويات',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
      ]),
      const SizedBox(height: 8),
      if (settlements.isEmpty)
        const Card(
          child: Padding(
            padding: EdgeInsets.all(18),
            child: Text('لا توجد تسويات مسجلة بعد.'),
          ),
        )
      else
        ...settlements.take(5).map(
          (s) => Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: ContentIdentity.of(ContentSection.financeSummary).soft,
                child: Icon(Icons.receipt_long_rounded,
                  color: ContentIdentity.of(ContentSection.financeSummary).accent),
              ),
              title: Text('${s['receipt_number'] ?? s['id']}'),
              subtitle: Text(
                '${s['payment_method'] == 'transfer' ? 'تحويل' : 'نقدي'} • '
                '${'${s['status']}' == 'reversed' ? 'ملغي' : 'مسجّل'} • '
                '${'${s['created_at'] ?? ''}'.length >= 10 ? '${s['created_at']}'.substring(0, 10) : ''}',
              ),
              trailing: Text(
                money(s['amount']),
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
              onTap: () => showAlinSettlementReceipt(
                context,
                s,
                partyName: widget.account.name,
                partyRole: widget.account.role,
              ),
            ),
          ),
        ),
    ];
  }

  Future<void> _runStep(Map<String, dynamic> order, LibraryStep step) async {
    if (step.finishes && !await confirmPickup(order)) return;
    await transition(order, step.nextStatus);
  }

  Widget _searchBox() => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: searchController,
      onChanged: (v) => setState(() => search = v),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'دوّر بالاسم، رقم التلفون أو رقم الطلب',
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: search.isEmpty
            ? null
            : IconButton(
                tooltip: 'مسح',
                onPressed: () {
                  searchController.clear();
                  setState(() => search = '');
                },
                icon: const Icon(Icons.close_rounded),
              ),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: ident.accent.withValues(alpha: .25)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: ident.accent.withValues(alpha: .25)),
        ),
      ),
    ),
  );

  Widget _printListPanel() {
    final lines = LibraryTools.printList(orders);
    if (lines.isEmpty) return const SizedBox.shrink();
    final id = ContentIdentity.of(ContentSection.libraryWork);
    final total = lines.fold<int>(0, (s, l) => s + l.copies);
    final shown = printListOpen ? lines : lines.take(4).toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: id.accent.withValues(alpha: .25)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              color: id.soft,
              padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 8, 10),
              child: Row(children: [
                Icon(Icons.format_list_numbered_rounded, color: id.accent),
                const SizedBox(width: 8),
                Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('قائمة الطباعة', style: TextStyle(
                      fontWeight: FontWeight.w900, fontSize: 16, color: id.deep)),
                    Text('${lines.length} عنوان • $total نسخة',
                      style: const TextStyle(fontSize: 12.5, color: BusinessBrand.muted)),
                  ],
                )),
                FilledButton.icon(
                  onPressed: () async {
                    try {
                      await LibraryTools.printPrintList(lines, widget.account.name);
                    } catch (e) {
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text('تعذر طباعة القائمة: ${'$e'.replaceFirst('Exception: ', '')}')));
                    }
                  },
                  style: FilledButton.styleFrom(backgroundColor: id.accent),
                  icon: const Icon(Icons.print_rounded, size: 18),
                  label: const Text('اطبعها'),
                ),
              ]),
            ),
            for (final l in shown)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Row(children: [
                  Expanded(child: Text(l.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700))),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: id.soft, borderRadius: BorderRadius.circular(99)),
                    child: Text('× ${l.copies}', style: TextStyle(
                      fontWeight: FontWeight.w900, color: id.deep)),
                  ),
                ]),
              ),
            if (lines.length > 4)
              TextButton(
                onPressed: () => setState(() => printListOpen = !printListOpen),
                child: Text(printListOpen ? 'أقل' : 'كل القائمة (${lines.length})'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _todayPanel(LibraryDay day) {
    final id = ContentIdentity.of(ContentSection.financeSummary);
    Widget item(String label, String value, Color color) => Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12.5, color: BusinessBrand.muted)),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(value, style: TextStyle(
            fontSize: 18, fontWeight: FontWeight.w900, color: color)),
        ),
      ]),
    );
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: id.accent.withValues(alpha: .25)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(Icons.today_rounded, color: id.accent, size: 20),
            const SizedBox(width: 6),
            Text('حساب اليوم', style: TextStyle(
              fontWeight: FontWeight.w900, fontSize: 15.5, color: id.deep)),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            item('سلّمت', '${day.delivered} طلب', BusinessBrand.ink),
            item('استلمت فلوس', money(day.cash), id.deep),
            item(profitLabel, money(day.profit), AdminUi.tealText),
          ]),
          if (day.cash > 0) ...[
            const SizedBox(height: 8),
            Text('سلّم للإدارة ${money(day.cash - day.profit)} من فلوس اليوم وتبقى حصتك ${money(day.profit)}',
              style: const TextStyle(fontSize: 12.5, color: BusinessBrand.muted)),
          ],
        ]),
      ),
    );
  }

  Widget _waitingBanner(int count) => Material(
    color: const Color(0xFFFDECEC),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: BusinessBrand.danger.withValues(alpha: .3)),
    ),
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      leading: const Icon(Icons.hourglass_bottom_rounded, color: BusinessBrand.danger),
      title: Text('$count طلب جاهز صارله يومين أو أكثر وما انستلم',
        style: const TextStyle(fontWeight: FontWeight.w800)),
      subtitle: const Text('اتصل بالطالب أو بلّغه بالواتساب'),
      trailing: const Icon(Icons.chevron_left_rounded),
      onTap: () => selectTab('ready'),
    ),
  );

  Future<void> notifyStudent(Map<String, dynamic> order) async {
    final uri = LibraryTools.readyMessage(order, widget.account.name);
    if (uri == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('رقم الطالب غير صالح للواتساب')));
      return;
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  /// Asks for the last four digits of the student's phone before handover.
  Future<bool> confirmPickup(Map<String, dynamic> order) async {
    final code = LibraryTools.pickupCode(order);
    final paid = '${order['payment_status']}' == 'paid';
    final controller = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(builder: (context, setLocal) {
        final typed = LibraryTools.digits(controller.text);
        final matches = code.isEmpty || typed == code;
        return AlertDialog(
          title: const Text('تأكيد التسليم'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                paid
                    ? 'سلّمت ${order['title'] ?? 'الطلب'} للطالب ${order['student_name'] ?? ''}؟'
                    : 'سلّمت ${order['title'] ?? 'الطلب'} للطالب ${order['student_name'] ?? ''} '
                          'واستلمت منه ${money(order['total'])}؟',
                style: const TextStyle(height: 1.6),
              ),
              if (code.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text('اطلب من الطالب آخر أربع أرقام من رقم تلفونه:',
                  style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                TextField(
                  controller: controller,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 22, letterSpacing: 8,
                    fontWeight: FontWeight.w900),
                  onChanged: (_) => setLocal(() {}),
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: '••••',
                    errorText: typed.length == 4 && !matches
                        ? 'الرقم ما يطابق، تأكد من الطالب' : null,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('لا، بعد'),
            ),
            FilledButton(
              onPressed: matches ? () => Navigator.pop(dialogContext, true) : null,
              child: const Text('نعم، سلّمته'),
            ),
          ],
        );
      }),
    );
    controller.dispose();
    return ok == true;
  }

  Future<void> _call(String phone) async {
    final clean = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (clean.isEmpty) return;
    await launchUrl(Uri.parse('tel:$clean'));
  }

  Widget orderCard(Map<String, dynamic> order) {
    final id = '${order['id']}';
    final status = '${order['status']}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: LibraryOrderCard(
        key: ValueKey(id),
        order: order,
        busy: busyOrders.contains(id),
        profitLabel: isPrinter ? 'ربح المطبعة' : 'ربحك',
        noteLabel: noteLabel,
        canPreview: '${order['kind']}' == 'booklet' &&
            const ['processing', 'printing', 'ready'].contains(status),
        onStep: (step) => _runStep(order, step),
        onCancel: () => cancel(order),
        onNote: () => saveLibraryNote(order),
        onPreview: () => openBookletPreview(order),
        onCall: () => _call('${order['student_phone'] ?? ''}'),
        onNotify: () => notifyStudent(order),
        onReceipt: () => printAlinOrderSlipFor(context, order),
      ),
    );
  }

}
