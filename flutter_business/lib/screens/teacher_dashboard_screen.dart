import 'package:flutter/material.dart';

import '../core/business_format.dart';
import '../core/teacher_summary.dart';
import '../data/business_finance_repository.dart';
import '../widgets/teacher_home_view.dart';
import '../widgets/business_brand.dart';
import '../data/business_repository.dart';
import '../models/business_account.dart';
import '../widgets/business_app_mark.dart';
import '../widgets/alin_receipt_template.dart';
import '../widgets/content_identity.dart';
import 'teacher_courses_screen.dart';
import 'teacher_publishing_screen.dart';
import 'teacher_profile_screen.dart';
import 'business_notifications_screen.dart';

class TeacherDashboardScreen extends StatefulWidget {
  final BusinessRepository repository;
  final BusinessAccount account;
  final Future<void> Function() onLogout;

  const TeacherDashboardScreen({
    super.key,
    required this.repository,
    required this.account,
    required this.onLogout,
  });

  @override
  State<TeacherDashboardScreen> createState() => _TeacherDashboardScreenState();
}

class _TeacherDashboardScreenState extends State<TeacherDashboardScreen> {
  List<Map<String, dynamic>> booklets = [];
  List<Map<String, dynamic>> orders = [];
  List<Map<String, dynamic>> settlements = [];

  /// Official amount owed to the teacher, when the finance service answers.
  num? officialBalance;
  bool loading = true;
  String? error;
  String tab = 'home';
  String bookletFilter = 'all';
  String orderFilter = 'all';
  int bookletLimit = 36;
  int orderLimit = 36;
  final bookletSearchController = TextEditingController();
  final orderSearchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    bookletSearchController.dispose();
    orderSearchController.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final client = widget.repository.client;
      final results = await Future.wait([
        client
            .from('booklets')
            .select(
              'id,title,subject,grade,term,edition,year,price,status,publish_status,published,is_published,teacher_approved,admin_note,created_at,updated_at',
            )
            .eq('teacher_id', widget.account.id)
            .isFilter('deleted_at', null)
            .order('created_at', ascending: false)
            .limit(200),
        client
            .from('alin_teacher_orders')
            .select(
              'id,order_number,title,kind,qty,unit_price,total,status,teacher_profit,created_at,updated_at,teacher_id,student_name',
            )
            .eq('teacher_id', widget.account.id)
            .order('created_at', ascending: false)
            .limit(300),
        client
            .from('teacher_settlements')
            .select(
              'id,receipt_number,teacher_id,amount,payment_method,status,note,created_at,updated_at',
            )
            .eq('teacher_id', widget.account.id)
            .order('created_at', ascending: false)
            .limit(200),
      ]);
      num? official;
      try {
        final summary = await widget.repository.financePartySummaryV2(
          role: 'teacher',
          partyId: widget.account.id,
        );
        if (summary.containsKey('remaining')) {
          official = number(summary['remaining']);
        }
      } catch (_) {
        // The local figure is shown if the finance service is unavailable.
      }
      if (!mounted) return;
      setState(() {
        officialBalance = official;
        booklets = (results[0] as List).cast<Map<String, dynamic>>();
        orders = (results[1] as List).cast<Map<String, dynamic>>();
        settlements = (results[2] as List).cast<Map<String, dynamic>>();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => error = '$e'.replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> openPublishing() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TeacherPublishingScreen(
          repository: widget.repository,
          account: widget.account,
        ),
      ),
    );
    if (mounted) await load();
  }

  Future<void> openProfile() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TeacherProfileScreen(
          repository: widget.repository,
          account: widget.account,
        ),
      ),
    );
    if (mounted) await load();
  }

  num number(dynamic value) => num.tryParse('$value') ?? 0;
  String money(dynamic value) => BusinessFormat.money(value);

  bool isDone(Map<String, dynamic> o) => const {
    'completed',
    'delivered',
    'done',
    'received',
    'settled',
  }.contains('${o['status']}'.toLowerCase());
  bool isCancelled(Map<String, dynamic> o) => const {
    'cancelled',
    'canceled',
    'rejected',
  }.contains('${o['status']}'.toLowerCase());

  String bookletStatus(Map<String, dynamic> b) {
    if (b['is_published'] == true ||
        b['published'] == true ||
        '${b['publish_status']}'.toLowerCase() == 'published') {
      return 'منشورة';
    }
    if (b['teacher_approved'] == true) return 'بانتظار النشر';
    final s = '${b['status'] ?? b['publish_status'] ?? ''}'.toLowerCase();
    if (s.contains('reject')) return 'مرفوضة';
    if (s.contains('review') || s.contains('pending')) return 'قيد المراجعة';
    return 'مسودة/قيد المراجعة';
  }

  static const tabs = ['home', 'booklets', 'orders', 'finance', 'courses'];

  static ContentSection sectionOf(String tab) => switch (tab) {
    'booklets' => ContentSection.teacherBooklets,
    'orders' => ContentSection.teacherOrders,
    'finance' => ContentSection.teacherFinance,
    'courses' => ContentSection.courses,
    _ => ContentSection.teacherHome,
  };

  ContentIdentity get ident => ContentIdentity.of(sectionOf(tab));

  void selectTab(String value) {
    if (tab == value) return;
    setState(() => tab = value);
  }

  Future<void> openNotifications() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BusinessNotificationsScreen(
          repository: widget.repository,
        ),
      ),
    );
  }

  Future<void> signOut() async => widget.onLogout();

  Widget _sidebar() => Container(
    width: 252,
    decoration: const BoxDecoration(gradient: BusinessBrand.heroGradient),
    child: SafeArea(child: Padding(
      padding: const EdgeInsets.fromLTRB(15, 22, 15, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(child: ListView(
          padding: EdgeInsets.zero,
          children: [
        Row(children: [
          const BusinessAppMark(size: 47),
          const SizedBox(width: 12),
          const Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('منصة الين', style: TextStyle(
                fontWeight: FontWeight.w900, color: Colors.white, fontSize: 19)),
              Text('بوابة المدرس', style: TextStyle(
                color: Color(0xFFA9DCD8), fontSize: 12)),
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
            const CircleAvatar(
              backgroundColor: Color(0xFF31647A),
              child: Icon(Icons.school_rounded, color: Colors.white),
            ),
            const SizedBox(width: 9),
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.account.name, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w900)),
                const Text('حساب المدرس', style: TextStyle(
                  color: Colors.white70, fontSize: 11)),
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
        _sideTab('home', 'الرئيسية'),
        _sideTab('booklets', 'ملازمي'),
        _sideTab('orders', 'المبيعات'),
        _sideTab('finance', 'الأرباح'),
        _sideTab('courses', 'دوراتي'),
        const SizedBox(height: 16),
        FilledButton.tonalIcon(
          onPressed: openPublishing,
          icon: const Icon(Icons.upload_file_rounded),
          label: const Text('رفع ومتابعة الملازم'),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFDDF8F0),
            foregroundColor: BusinessBrand.navy,
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
          ],
        )),
        const SizedBox(height: 7),
        Divider(color: Colors.white.withValues(alpha: .18)),
        _sideAction(Icons.notifications_none_rounded, 'الإشعارات', openNotifications),
        _sideAction(Icons.person_outline_rounded, 'الملف الشخصي', openProfile),
        _sideAction(Icons.logout_rounded, 'تسجيل الخروج', signOut),
      ]),
    )),
  );

  Widget _sideTab(String value, String label) {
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
                color: Colors.white, fontWeight: selected
                  ? FontWeight.w900 : FontWeight.w700))),
              if (selected)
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

  Widget _sideAction(IconData icon, String label, Future<void> Function() action) =>
    Padding(padding: const EdgeInsets.only(top: 2),
      child: TextButton.icon(
        onPressed: action,
        icon: Icon(icon, color: Colors.white70, size: 19),
        label: Text(label, style: const TextStyle(
          color: Colors.white70, fontWeight: FontWeight.w700)),
        style: TextButton.styleFrom(alignment: Alignment.centerRight),
      ),
    );

  Widget _mobileBar() {
    final id = ident;
    const items = [
      (Icons.dashboard_outlined, Icons.dashboard_rounded, 'الرئيسية'),
      (Icons.menu_book_outlined, Icons.menu_book_rounded, 'ملازمي'),
      (Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'المبيعات'),
      (Icons.wallet_outlined, Icons.wallet_rounded, 'الأرباح'),
      (Icons.video_library_outlined, Icons.video_library_rounded, 'دوراتي'),
    ];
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
        onDestinationSelected: (index) => selectTab(tabs[index]),
        destinations: [
          for (final (icon, selected, label) in items)
            NavigationDestination(icon: Icon(icon),
              selectedIcon: Icon(selected), label: label),
        ],
      ),
    );
  }

  Widget _hero(num earned, num paid, num balance) {
    String n(num v) => loading ? '…' : BusinessFormat.grouped(v);
    String m(num v) => loading ? '…' : money(v);
    return switch (tab) {
      'booklets' => ContentHero(
        section: ContentSection.teacherBooklets,
        stats: [
          ContentStat('كل الملازم', n(booklets.length),
            onTap: () => setState(() => bookletFilter = 'all')),
          ContentStat('منشورة', n(booklets.where(
            (b) => bookletStatus(b) == 'منشورة').length),
            onTap: () => setState(() => bookletFilter = 'منشورة')),
          ContentStat('مرفوضة', n(booklets.where(
            (b) => bookletStatus(b) == 'مرفوضة').length),
            onTap: () => setState(() => bookletFilter = 'مرفوضة')),
        ],
        actionLabel: 'رفع ملزمة',
        actionIcon: Icons.upload_file_rounded,
        onAction: openPublishing,
        onRefresh: load,
      ),
      'orders' => ContentHero(
        section: ContentSection.teacherOrders,
        stats: [
          ContentStat('كل الطلبات', n(orders.length),
            onTap: () => setState(() => orderFilter = 'all')),
          ContentStat('مكتملة', n(orders.where(isDone).length),
            onTap: () => setState(() => orderFilter = 'completed')),
          ContentStat('قيد التنفيذ', n(orders.where(
            (o) => !isDone(o) && !isCancelled(o)).length),
            onTap: () => setState(() => orderFilter = 'active')),
        ],
        onRefresh: load,
      ),
      _ => ContentHero(
        section: ContentSection.teacherFinance,
        stats: [
          ContentStat('إجمالي الأرباح', m(earned)),
          ContentStat('المدفوع', m(paid)),
          ContentStat('الرصيد الحالي', m(balance)),
        ],
        onRefresh: load,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final completedOrders = orders.where(isDone).toList();
    final earned = completedOrders.fold<num>(
      0, (sum, o) => sum + number(o['teacher_profit']));
    final paid = settlements.where((row) =>
      const {'paid','received'}.contains('${row['status']}'.toLowerCase()))
      .fold<num>(0, (sum, row) => sum + number(row['amount']));
    final balance = earned - paid;
    return LayoutBuilder(builder: (context, layout) {
      final desktop = layout.maxWidth >= 1020;
      final tablet = layout.maxWidth >= 680;
      final sidePadding = desktop ? 28.0 : tablet ? 22.0 : 13.0;
      return Scaffold(
        backgroundColor: BusinessBrand.background,
        appBar: desktop ? null : AppBar(
          backgroundColor: Colors.white,
          foregroundColor: BusinessBrand.navy,
          automaticallyImplyLeading: false,
          titleSpacing: 14,
          title: Row(children: [
            const BusinessAppMark(size: 37),
            const SizedBox(width: 9),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('لوحة المدرس', style: TextStyle(
                fontSize: 16, fontWeight: FontWeight.w900)),
              Text(widget.account.name, maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, color: BusinessBrand.muted)),
            ])),
          ]),
          actions: [
            IconButton(
              tooltip: 'رفع ملزمة',
              onPressed: openPublishing,
              icon: const Icon(Icons.upload_file_rounded),
            ),
            IconButton(
              tooltip: 'الإشعارات',
              onPressed: openNotifications,
              icon: const Icon(Icons.notifications_none_rounded),
            ),
            PopupMenuButton<String>(
              tooltip: 'إعدادات الحساب',
              onSelected: (action) {
                if (action == 'profile') openProfile();
                if (action == 'logout') signOut();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'profile', child: Text('الملف الشخصي')),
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
        bottomNavigationBar: desktop ? null : _mobileBar(),
        body: Row(children: [
          if (desktop) _sidebar(),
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
                key: ValueKey('teacher-tab-$tab'),
                child: RefreshIndicator(
                  onRefresh: load,
                  child: ListView(
                    // Each tab keeps its own scroll position.
                    key: PageStorageKey('teacher-scroll-$tab'),
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(sidePadding, desktop ? 28 : 16,
                      sidePadding, 28),
                    children: [
                      Center(child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1180),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: _tabBody(earned, paid,
                            balance < 0 ? 0 : balance),
                        ),
                      )),
                    ],
                  ),
                ),
              ),
            ),
          )),
        ]),
      );
    });
  }

  List<Widget> _tabBody(num earned, num paid, num balance) {
    if (tab == 'courses') {
      return [TeacherCoursesScreen(
        repository: widget.repository,
        account: widget.account,
        embedded: true,
      )];
    }
    final status = <Widget>[
      if (loading)
        const Padding(padding: EdgeInsets.all(40),
          child: Center(child: CircularProgressIndicator()))
      else if (error != null)
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BusinessBrand.pastelCard(BusinessBrand.danger,
            strength: .07),
          child: Column(children: [
            Text(error!, textAlign: TextAlign.center),
            const SizedBox(height: 10),
            FilledButton.icon(onPressed: load,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('إعادة المحاولة')),
          ]),
        ),
    ];
    if (tab == 'home') {
      if (status.isNotEmpty) return status;
      return [
        TeacherHomeView(
          name: widget.account.name,
          summary: TeacherSummary.build(
            booklets: booklets,
            orders: orders,
            settlements: settlements,
            now: DateTime.now(),
          ),
          officialBalance: officialBalance,
          onUpload: openPublishing,
          onOpenBooklets: () => selectTab('booklets'),
          onOpenOrders: () => selectTab('orders'),
          onOpenFinance: () => selectTab('finance'),
          onOpenCourses: () => selectTab('courses'),
          onRefresh: load,
        ),
      ];
    }
    return [
      _hero(earned, paid, balance),
      const SizedBox(height: 14),
      if (status.isNotEmpty) ...status
      else if (tab == 'booklets') _booklets()
      else if (tab == 'orders') _orders()
      else _finance(earned, paid, balance),
    ];
  }

  Widget _filterChip(String label, String value, String selected,
      ValueChanged<String> select) => Padding(
    padding: const EdgeInsetsDirectional.only(end: 7),
    child: ChoiceChip(
      label: Text(label), selected: selected == value,
      onSelected: (_) => select(value),
    ),
  );

  Widget _searchBox(TextEditingController controller, String label) =>
      TextField(
        controller: controller,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          hintText: label,
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: controller.text.isEmpty ? null : IconButton(
            tooltip: 'مسح البحث',
            onPressed: () {
              controller.clear();
              setState(() {});
            },
            icon: const Icon(Icons.close_rounded),
          ),
          filled: true,
          fillColor: ident.soft.withValues(alpha: .7),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
        ),
      );

  Widget _booklets() {
    final q = bookletSearchController.text.trim().toLowerCase();
    final filtered = booklets.where((b) {
      final st = bookletStatus(b);
      if (bookletFilter != 'all' && bookletFilter != st) return false;
      if (q.isEmpty) return true;
      return [
        b['title'], b['subject'], b['grade'], b['year'], b['edition']
      ].map((v) => '${v ?? ''}'.toLowerCase()).join(' ').contains(q);
    }).toList();

    if (booklets.isEmpty) {
      return const _TeacherEmpty(text: 'لا توجد ملازم مرتبطة بحسابك حالياً');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _searchBox(bookletSearchController, 'ابحث عن ملزمة أو مادة أو صف'),
        const SizedBox(height: 10),
        SingleChildScrollView(scrollDirection: Axis.horizontal,
          child: Row(children: [
            _filterChip('الكل', 'all', bookletFilter,
              (v) => setState(() => bookletFilter = v)),
            for (final state in [
              'منشورة', 'بانتظار النشر', 'قيد المراجعة',
              'مسودة/قيد المراجعة', 'مرفوضة',
            ]) _filterChip(state, state, bookletFilter,
              (v) => setState(() => bookletFilter = v)),
          ]),
        ),
        const SizedBox(height: 9),
        Text('${filtered.length} ملزمة مطابقة',
          style: const TextStyle(color: BusinessBrand.muted)),
        const SizedBox(height: 9),
        if (filtered.isEmpty)
          const _TeacherEmpty(text: 'لا توجد ملازم مطابقة للبحث'),
        _grid(filtered.take(bookletLimit).map(_bookletCard).toList()),
        if (filtered.length > bookletLimit)
          OutlinedButton.icon(
            onPressed: () => setState(() => bookletLimit += 36),
            icon: const Icon(Icons.expand_more_rounded),
            label: const Text('عرض المزيد من الملازم'),
          ),
      ],
    );
  }

  /// Two columns of cards on wide screens, one on phones.
  Widget _grid(List<Widget> cards) => LayoutBuilder(builder: (context, box) {
    if (box.maxWidth < 860 || cards.length < 2) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch,
        children: cards);
    }
    final w = (box.maxWidth - 12) / 2;
    return Wrap(spacing: 12, children: [
      for (final c in cards) SizedBox(width: w, child: c),
    ]);
  });

  Widget _tile(IconData icon) {
    final id = ident;
    return Container(
      width: 44, height: 44,
      decoration: BoxDecoration(
        color: id.soft,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Icon(icon, color: id.accent),
    );
  }

  Widget _subTitle(String text, IconData icon) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 9),
    child: Row(children: [
      Icon(icon, size: 20, color: ident.accent),
      const SizedBox(width: 7),
      Expanded(child: Text(text, style: TextStyle(
        fontSize: 16.5, fontWeight: FontWeight.w900, color: ident.deep))),
    ]),
  );

  Widget _bookletCard(Map<String, dynamic> b) {
    final st = bookletStatus(b);
    final code = switch (st) {
      'منشورة' => 'published',
      'مرفوضة' => 'rejected',
      'قيد المراجعة' || 'بانتظار النشر' => 'pending',
      _ => 'draft',
    };
    final note = '${b['admin_note'] ?? ''}'.trim();
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: ident.accent.withValues(alpha: .14)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            _tile(Icons.menu_book_rounded),
            const SizedBox(width: 11),
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${b['title'] ?? 'ملزمة'}', maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                const SizedBox(height: 2),
                Text(
                  [b['subject'], b['grade'], b['year']]
                    .where((x) => '${x ?? ''}'.trim().isNotEmpty).join(' • '),
                  style: const TextStyle(fontSize: 12.5, color: BusinessBrand.muted),
                ),
                const SizedBox(height: 6),
                ContentStatusPill(code, label: st),
              ],
            )),
            const SizedBox(width: 8),
            Text(money(b['price']), style: TextStyle(
              fontWeight: FontWeight.w900, color: ident.deep)),
          ]),
          if (code == 'rejected' && note.isNotEmpty && note != 'null') ...[
            const SizedBox(height: 8),
            Text('ملاحظة الإدارة: $note', style: const TextStyle(
              color: Color(0xFFC43D45), fontSize: 12.5,
              fontWeight: FontWeight.w700)),
          ],
        ]),
      ),
    );
  }

  Widget _orderCard(Map<String, dynamic> o) {
    final (code, label, icon) = isCancelled(o)
      ? ('rejected', 'ملغى', Icons.cancel_outlined)
      : isDone(o)
      ? ('published', 'مكتمل', Icons.check_circle_outline_rounded)
      : ('pending', 'قيد التنفيذ', Icons.schedule_rounded);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: ident.accent.withValues(alpha: .14)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Row(children: [
          _tile(icon),
          const SizedBox(width: 11),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${o['title'] ?? 'ملزمة'}', maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
              const SizedBox(height: 2),
              Text('الطالب: ${_studentName(o)}',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              Text('${o['order_number'] ?? o['id']} • ${o['qty'] ?? 1} نسخة • ${_date(o['created_at'])}',
                style: const TextStyle(fontSize: 12, color: BusinessBrand.muted)),
            ],
          )),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            ContentStatusPill(code, label: label),
            const SizedBox(height: 6),
            Text(money(o['total']), style: const TextStyle(
              fontWeight: FontWeight.w900)),
            Text('ربحك ${money(o['teacher_profit'])}', style: const TextStyle(
              fontSize: 11.5, color: Color(0xFF0E8A5F),
              fontWeight: FontWeight.w800)),
          ]),
        ]),
      ),
    );
  }

  String _studentName(Map<String, dynamic> order) {
    final name = '${order['student_name'] ?? ''}'.trim();
    return name.isEmpty ? 'غير مسجل' : name;
  }

  Widget _teacherProfitDetails() {
    final completed = orders.where(isDone).toList();
    if (completed.isEmpty) {
      return const _TeacherEmpty(text: 'لا توجد أرباح مكتملة بعد');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _subTitle('تفاصيل أرباح الطلبات المكتملة', Icons.trending_up_rounded),
        _grid(completed.map((o) => Card(
          margin: const EdgeInsets.only(bottom: 9),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(_studentName(o),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                const SizedBox(height: 5),
                Text('${o['title'] ?? 'ملزمة'} • ${o['qty'] ?? 1} نسخة',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 5),
                Text('طلب: ${o['order_number'] ?? o['id']} • ${_date(o['created_at'])}',
                    style: const TextStyle(fontSize: 12)),
                const Divider(height: 20),
                Row(
                  children: [
                    Expanded(child: Text('قيمة الطلب: ${money(o['total'])}')),
                    Text('ربح المدرس: ${money(o['teacher_profit'])}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF0E8A5F),
                        )),
                  ],
                ),
              ],
            ),
          ),
        )).toList()),
      ],
    );
  }

  Widget _orders() {
    final q = orderSearchController.text.trim().toLowerCase();
    final filtered = orders.where((o) {
      if (orderFilter == 'completed' && !isDone(o)) return false;
      if (orderFilter == 'cancelled' && !isCancelled(o)) return false;
      if (orderFilter == 'active' && (isDone(o) || isCancelled(o))) return false;
      if (q.isEmpty) return true;
      return [o['order_number'], o['id'], o['title'], o['student_name']]
        .map((v) => '${v ?? ''}'.toLowerCase()).join(' ').contains(q);
    }).toList();

    if (orders.isEmpty) {
      return const _TeacherEmpty(text: 'لا توجد طلبات مرتبطة بملازمك حالياً');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _searchBox(orderSearchController, 'ابحث برقم الطلب أو الطالب أو الملزمة'),
        const SizedBox(height: 10),
        SingleChildScrollView(scrollDirection: Axis.horizontal,
          child: Row(children: [
            _filterChip('الكل', 'all', orderFilter,
              (v) => setState(() => orderFilter = v)),
            _filterChip('قيد التنفيذ', 'active', orderFilter,
              (v) => setState(() => orderFilter = v)),
            _filterChip('مكتملة', 'completed', orderFilter,
              (v) => setState(() => orderFilter = v)),
            _filterChip('ملغاة', 'cancelled', orderFilter,
              (v) => setState(() => orderFilter = v)),
          ]),
        ),
        const SizedBox(height: 9),
        Text('${filtered.length} طلب مطابق',
          style: const TextStyle(color: BusinessBrand.muted)),
        const SizedBox(height: 9),
        if (filtered.isEmpty)
          const _TeacherEmpty(text: 'لا توجد مبيعات مطابقة'),
        _grid(filtered.take(orderLimit).map(_orderCard).toList()),
        if (filtered.length > orderLimit)
          OutlinedButton.icon(
            onPressed: () => setState(() => orderLimit += 36),
            icon: const Icon(Icons.expand_more_rounded),
            label: const Text('عرض المزيد من المبيعات'),
          ),
      ],
    );
  }

  Widget _finance(num earned, num paid, num balance) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _teacherProfitDetails(),
        const SizedBox(height: 16),
        _subTitle('التسويات السابقة', Icons.receipt_long_rounded),
        const SizedBox(height: 8),
        if (settlements.isEmpty)
          const _TeacherEmpty(text: 'لا توجد تسويات سابقة')
        else
          _grid(settlements.map(
            (s) => Card(
              margin: const EdgeInsets.only(bottom: 9),
              child: ListTile(
                leading: _tile(Icons.receipt_long_rounded),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
                title: Text(
                  '${s['receipt_number'] ?? s['id']}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(
                  '${_date(s['created_at'])}${_method(s['payment_method']).isNotEmpty ? ' — ${_method(s['payment_method'])}' : ''}',
                ),
                trailing: Text(
                  money(s['amount']),
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: Colors.green,
                  ),
                ),
                onTap: () => showAlinSettlementReceipt(
                  context,
                  s,
                  partyName: widget.account.name,
                  partyRole: 'teacher',
                ),
              ),
            ),
          ).toList()),
      ],
    );
  }

  static String _method(dynamic value) {
    final v = '${value ?? ''}'.trim();
    return switch (v.toLowerCase()) {
      '' || 'null' => '',
      'cash' => 'نقداً',
      'transfer' || 'bank' || 'bank_transfer' => 'تحويل',
      'zaincash' || 'zain_cash' => 'زين كاش',
      'card' => 'بطاقة',
      _ => v,
    };
  }

  static String _date(dynamic value) {
    final s = '${value ?? ''}';
    return s.length >= 10 ? s.substring(0, 10) : s;
  }
}

class _TeacherEmpty extends StatelessWidget {
  final String text;
  const _TeacherEmpty({required this.text});
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(22),
      child: Center(child: Text(text)),
    ),
  );
}
