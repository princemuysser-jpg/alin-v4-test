import 'dart:async';

import 'package:flutter/material.dart';

import '../core/business_format.dart';
import '../core/pack_pricing.dart';
import '../data/business_repository.dart';
import '../data/business_supplier_repository.dart';
import '../models/business_account.dart';
import '../widgets/alin_receipt_template.dart';
import '../widgets/business_app_mark.dart';
import '../widgets/business_brand.dart';
import '../widgets/business_notification_bell.dart';
import '../widgets/content_identity.dart';
import '../data/store_image_uploader.dart';
import 'supplier_proposal_screen.dart';
import 'supplier_statement_screen.dart';

/// The stationery supplier's page: orders to hand to the courier, their items
/// and stock, and what the platform owes them.
class SupplierDashboardScreen extends StatefulWidget {
  final BusinessRepository repository;
  final BusinessAccount account;
  final Future<void> Function() onLogout;

  const SupplierDashboardScreen({
    super.key,
    required this.repository,
    required this.account,
    required this.onLogout,
  });

  @override
  State<SupplierDashboardScreen> createState() => _SupplierDashboardScreenState();
}

class _SupplierDashboardScreenState extends State<SupplierDashboardScreen> {
  static const tabs = ['home', 'orders', 'products', 'account'];

  String tab = 'home';
  Map<String, dynamic> data = {};
  bool loading = true;
  String? error;
  String search = '';
  final Set<String> savingStock = {};
  final Set<String> savingOrders = {};

  /// Null until database step 042 answers; the buttons stay hidden before that.
  List<Map<String, dynamic>>? proposals;
  Timer? _timer;

  static num _n(dynamic v) => num.tryParse('${v ?? ''}') ?? 0;
  static String money(dynamic v) => BusinessFormat.money(_n(v));

  List<Map<String, dynamic>> _list(String key) {
    final raw = data[key];
    return raw is List
        ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : [];
  }

  List<Map<String, dynamic>> get openOrders => _list('open_orders');
  List<Map<String, dynamic>> get toPrepare => openOrders.where(_waiting).toList();
  List<Map<String, dynamic>> get products => _list('products');

  static String _mark(Map<String, dynamic> o) {
    final v = '${o['supplier_status'] ?? ''}';
    return v == 'null' ? '' : v;
  }

  static bool _taken(Map<String, dynamic> o) =>
      const {'picked_up', 'out_for_delivery'}.contains('${o['status']}');

  static bool _waiting(Map<String, dynamic> o) => !_taken(o) && _mark(o).isEmpty;
  List<Map<String, dynamic>> get rows => _list('rows');
  List<Map<String, dynamic>> get settlements => _list('settlements');

  static ContentSection sectionOf(String tab) => switch (tab) {
    'orders' => ContentSection.supplierOrders,
    'products' => ContentSection.supplierProducts,
    'account' => ContentSection.financeSummary,
    _ => ContentSection.supplierHome,
  };

  ContentIdentity get ident => ContentIdentity.of(sectionOf(tab));

  @override
  void initState() {
    super.initState();
    load();
    _timer = Timer.periodic(const Duration(seconds: 45), (_) => load(quiet: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> load({bool quiet = false}) async {
    if (!quiet) {
      setState(() {
        loading = data.isEmpty;
        error = null;
      });
    }
    try {
      final next = await widget.repository.supplierSummary();
      if (!mounted) return;
      setState(() {
        data = next;
        loading = false;
        error = null;
      });
      if (!quiet) unawaited(loadProposals());
    } catch (e) {
      if (!mounted || quiet) return;
      setState(() {
        loading = false;
        error = '$e'.replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> loadProposals() async {
    try {
      final rows = await widget.repository.supplierProposals();
      if (mounted) setState(() => proposals = rows);
    } catch (_) {
      // The rest of the page works without it.
    }
  }

  Future<void> propose() async {
    final sent = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => SupplierProposalScreen(
        repository: widget.repository, supplierId: widget.account.id),
    ));
    if (sent != true || !mounted) return;
    _say('وصلت للإدارة. من توافق تطلع بالمتجر ويوصلك إشعار');
    await loadProposals();
  }

  Future<void> cancelProposal(Map<String, dynamic> p) async {
    try {
      await widget.repository.supplierCancelProposal('${p['id']}');
      if (mounted) _say('سحبتها');
    } catch (e) {
      if (mounted) _say(supplierErrorText(e));
    }
    await loadProposals();
  }

  void openStatement() => Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => SupplierStatementScreen(
      repository: widget.repository, supplierName: widget.account.name),
  ));

  void selectTab(String value) {
    setState(() => tab = value);
    if (value == 'products' && proposals != null) unawaited(loadProposals());
  }

  Future<void> setStock(Map<String, dynamic> p, num stock) async {
    final id = '${p['id']}';
    setState(() => savingStock.add(id));
    try {
      await widget.repository.supplierSetStock(id, stock);
      await load(quiet: true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e'.replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => savingStock.remove(id));
    }
  }

  void _say(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> markOrder(
    Map<String, dynamic> o,
    String? status, {
    bool stopProduct = true,
    String note = '',
  }) async {
    final id = '${o['id']}';
    if (savingOrders.contains(id)) return;
    setState(() => savingOrders.add(id));
    try {
      await widget.repository.supplierSetOrderStatus(id, status,
        stopProduct: stopProduct, note: note);
      await load(quiet: true);
      if (!mounted) return;
      _say(switch (status) {
        'ready' => 'تمام، انعرف إنه جاهز',
        'unavailable' => 'بلّغنا الإدارة، راح يحچون ويا الطالب',
        _ => 'رجع للتجهيز',
      });
    } catch (e) {
      if (mounted) _say(supplierErrorText(e));
    } finally {
      if (mounted) setState(() => savingOrders.remove(id));
    }
  }

  Future<void> reportUnavailable(Map<String, dynamic> o) async {
    final c = TextEditingController();
    var stop = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dc) => StatefulBuilder(builder: (dc, set) => AlertDialog(
        title: const Text('المادة ما موجودة عندك؟'),
        content: SingleChildScrollView(child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('${o['title'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            const Text('نبلّغ الإدارة هسه حتى تتصل بالطالب.'),
            const SizedBox(height: 12),
            TextField(
              controller: c,
              decoration: const InputDecoration(
                labelText: 'ملاحظة (اختياري)',
                hintText: 'مثلاً: عندي لون ثاني',
              ),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: stop,
              onChanged: (v) => set(() => stop = v ?? true),
              title: const Text('خلصت، وقّف بيعها بالمتجر'),
            ),
          ],
        )),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dc, false), child: const Text('رجوع')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFC43D45)),
            onPressed: () => Navigator.pop(dc, true),
            child: const Text('بلّغ الإدارة'),
          ),
        ],
      )),
    );
    final note = c.text;
    WidgetsBinding.instance.addPostFrameCallback((_) => c.dispose());
    if (ok == true) await markOrder(o, 'unavailable', stopProduct: stop, note: note);
  }

  Future<void> editStock(Map<String, dynamic> p) async {
    final c = TextEditingController(text: '${_n(p['stock']).toInt()}');
    final value = await showDialog<num>(
      context: context,
      builder: (dc) => AlertDialog(
        title: Text('${p['name'] ?? 'المادة'}'),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'شكد قطعة عندك هسه؟'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dc), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.pop(dc, num.tryParse(c.text.trim())),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    c.dispose();
    if (value != null && value >= 0) await setStock(p, value);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final desktop = box.maxWidth >= 980;
      final pad = desktop ? 28.0 : 12.0;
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
              position: Tween<Offset>(begin: const Offset(0, .025), end: Offset.zero)
                  .animate(animation),
              child: child,
            ),
          ),
          child: KeyedSubtree(
            key: ValueKey('supplier-tab-$tab'),
            child: RefreshIndicator(
              onRefresh: load,
              child: ListView(
                key: PageStorageKey('supplier-scroll-$tab'),
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(pad, desktop ? 28 : 16, pad, 40),
                children: [
                  Center(child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1180),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: _body(desktop),
                    ),
                  )),
                ],
              ),
            ),
          ),
        ),
      );
      if (desktop) {
        return Scaffold(body: Row(children: [_sidebar(), Expanded(child: body)]));
      }
      return Scaffold(
        appBar: AppBar(
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('لوحة المورّد', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
            Text(widget.account.name, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w400)),
          ]),
          actions: [
            BusinessNotificationBell(repository: widget.repository,
              onOpenOrder: () => selectTab('orders')),
            IconButton(onPressed: load, icon: const Icon(Icons.refresh_rounded)),
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'logout') widget.onLogout();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'logout', child: Text('تسجيل الخروج')),
              ],
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(3),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              height: 3,
              decoration: BoxDecoration(gradient: ident.gradient),
            ),
          ),
        ),
        bottomNavigationBar: _mobileBar(),
        body: body,
      );
    });
  }

  Widget _mobileBar() {
    final id = ident;
    final out = products.where((p) => _n(p['stock']) <= 0).length;
    return NavigationBarTheme(
      data: NavigationBarThemeData(
        labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
          fontSize: 11.5,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w900 : FontWeight.w600,
          color: s.contains(WidgetState.selected) ? id.deep : BusinessBrand.muted,
        )),
        iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
          color: s.contains(WidgetState.selected) ? id.accent : BusinessBrand.muted,
        )),
      ),
      child: NavigationBar(
        height: 68,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.black26,
        elevation: 6,
        indicatorColor: id.soft,
        selectedIndex: tabs.indexOf(tab),
        onDestinationSelected: (i) => selectTab(tabs[i]),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard_rounded), label: 'الرئيسية'),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: toPrepare.isNotEmpty,
              label: Text('${toPrepare.length}'),
              backgroundColor: ContentIdentity.alinOrange,
              child: const Icon(Icons.local_shipping_outlined),
            ),
            selectedIcon: const Icon(Icons.local_shipping_rounded),
            label: 'الطلبات',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: out > 0,
              label: Text('$out'),
              child: const Icon(Icons.inventory_2_outlined),
            ),
            selectedIcon: const Icon(Icons.inventory_2_rounded),
            label: 'موادي',
          ),
          const NavigationDestination(icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet_rounded), label: 'حسابي'),
        ],
      ),
    );
  }

  Widget _sidebar() => Container(
    width: 252,
    decoration: const BoxDecoration(gradient: BusinessBrand.heroGradient),
    child: SafeArea(child: Padding(
      padding: const EdgeInsets.fromLTRB(15, 22, 15, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(child: ListView(padding: EdgeInsets.zero, children: [
          const Row(children: [
            BusinessAppMark(size: 47),
            SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('منصة الين', style: TextStyle(fontWeight: FontWeight.w900, color: Colors.white, fontSize: 19)),
              Text('بوابة المورّد', style: TextStyle(color: Color(0xFFF5D9A8), fontSize: 12)),
            ])),
          ]),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .09),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(children: [
              CircleAvatar(
                backgroundColor: ContentIdentity.of(ContentSection.supplierHome).accent,
                child: const Icon(Icons.storefront_rounded, color: Colors.white),
              ),
              const SizedBox(width: 9),
              Expanded(child: Text(widget.account.name, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900))),
              BusinessNotificationBell(repository: widget.repository, color: Colors.white,
                onOpenOrder: () => selectTab('orders')),
            ]),
          ),
          const SizedBox(height: 22),
          _sideTab('home', 'الرئيسية'),
          _sideTab('orders', 'طلبات للتجهيز', badge: toPrepare.length),
          _sideTab('products', 'موادي'),
          _sideTab('account', 'حسابي'),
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
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            child: Row(children: [
              Container(
                width: 34, height: 34,
                decoration: BoxDecoration(gradient: id.gradient, borderRadius: BorderRadius.circular(11)),
                child: Icon(id.icon, color: Colors.white, size: 19),
              ),
              const SizedBox(width: 11),
              Expanded(child: Text(label, style: TextStyle(color: Colors.white,
                fontWeight: selected ? FontWeight.w900 : FontWeight.w700))),
              if (badge > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(color: ContentIdentity.alinOrange,
                    borderRadius: BorderRadius.circular(99)),
                  child: Text('$badge', style: const TextStyle(color: Colors.white,
                    fontSize: 11, fontWeight: FontWeight.w900)),
                ),
            ]),
          ),
        ),
      ),
    );
  }

  List<Widget> _status() => [
    if (loading)
      const Padding(padding: EdgeInsets.all(36), child: Center(child: CircularProgressIndicator()))
    else if (error != null)
      Card(child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Text(error!, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          FilledButton.icon(onPressed: load, icon: const Icon(Icons.refresh_rounded),
            label: const Text('إعادة المحاولة')),
        ]),
      )),
  ];

  Widget _empty(String text) => Card(child: Padding(
    padding: const EdgeInsets.all(26),
    child: Column(children: [
      Icon(ident.icon, size: 40, color: ident.accent),
      const SizedBox(height: 8),
      Text(text, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800)),
    ]),
  ));

  Widget _grid(List<Widget> cards, bool wide) {
    if (!wide || cards.length < 2) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: cards);
    }
    return LayoutBuilder(builder: (context, box) {
      final w = (box.maxWidth - 12) / 2;
      return Wrap(spacing: 12, children: [for (final c in cards) SizedBox(width: w, child: c)]);
    });
  }

  List<Widget> _body(bool wide) {
    final status = _status();
    String n(num v) => loading ? '…' : BusinessFormat.grouped(v);
    String m(num v) => loading ? '…' : money(v);
    final pending = _n(data['pending']);
    switch (tab) {
      case 'orders':
        return [
          ContentHero(
            section: ContentSection.supplierOrders,
            tagline: 'جهّزها، والمندوب يمر ياخذها منك',
            stats: [
              ContentStat('للتجهيز', n(toPrepare.length)),
              ContentStat('قطعة', n(toPrepare.fold<num>(0, (s, o) => s + orderPieces(o)))),
              ContentStat('جاهز', n(openOrders.where((o) => !_taken(o) && _mark(o) == 'ready').length)),
            ],
            onRefresh: load,
          ),
          const SizedBox(height: 14),
          if (status.isNotEmpty) ...status
          else if (openOrders.isEmpty) _empty('ماكو طلبات عليك هسه')
          else ...[
            if (toPrepare.isNotEmpty) ...[
              _title('لازم تجهّزها', Icons.inventory_rounded),
              _grid(toPrepare.map(_orderCard).toList(), wide),
              const SizedBox(height: 8),
            ],
            for (final (title, icon, list) in [
              ('تنتظر الإدارة', Icons.phone_in_talk_rounded,
                openOrders.where((o) => !_taken(o) && _mark(o) == 'unavailable')),
              ('جاهزة، المندوب يمر عليها', Icons.check_circle_rounded,
                openOrders.where((o) => !_taken(o) && _mark(o) == 'ready')),
              ('عند المندوب', Icons.local_shipping_rounded, openOrders.where(_taken)),
            ])
              if (list.isNotEmpty) ...[
                _title(title, icon),
                _grid(list.map(_orderCard).toList(), wide),
                const SizedBox(height: 8),
              ],
          ],
        ];
      case 'products':
        final q = search.trim();
        final shown = q.isEmpty ? products
            : products.where((p) => '${p['name']}'.contains(q)).toList();
        return [
          ContentHero(
            section: ContentSection.supplierProducts,
            tagline: 'خلّي العدد مضبوط، والمادة اللي تخلص تختفي من المتجر',
            stats: [
              ContentStat('المواد', n(products.length)),
              ContentStat('خلصانة', n(products.where((p) => _n(p['stock']) <= 0).length)),
              ContentStat('قليلة', n(products.where((p) =>
                _n(p['stock']) > 0 && _n(p['stock']) <= _n(p['low_stock_limit'])).length)),
            ],
            actionLabel: proposals == null ? null : 'اقترح مادة جديدة',
            onAction: proposals == null ? null : propose,
            onRefresh: load,
          ),
          const SizedBox(height: 14),
          if (proposals?.isNotEmpty ?? false) ...[
            _title('موادي المقترحة', Icons.add_business_rounded),
            _grid(proposals!.take(6).map(_proposalCard).toList(), wide),
            const SizedBox(height: 8),
          ],
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TextField(
              onChanged: (v) => setState(() => search = v),
              decoration: InputDecoration(
                hintText: 'دوّر على مادة',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
              ),
            ),
          ),
          if (status.isNotEmpty) ...status
          else if (shown.isEmpty) _empty('ماكو مواد مربوطة بحسابك بعد')
          else _grid(shown.map(_productCard).toList(), wide),
        ];
      case 'account':
        return [
          ContentHero(
            section: ContentSection.financeSummary,
            title: 'حسابي',
            tagline: 'حقك من كل بيعة، والتسويات اللي استلمتها',
            stats: [
              ContentStat('باقيلك', m(pending)),
              ContentStat('استلمت', m(_n(data['settled']))),
              ContentStat('البيعات', n(_n(data['sold_count']))),
            ],
            actionLabel: proposals == null ? null : 'كشف حساب للطباعة',
            actionIcon: Icons.print_rounded,
            onAction: proposals == null ? null : openStatement,
            onRefresh: load,
          ),
          const SizedBox(height: 14),
          if (status.isNotEmpty) ...status
          else ...[
            if (settlements.isNotEmpty) ...[
              _title('التسويات', Icons.receipt_long_rounded),
              for (final s in settlements)
                Card(child: ListTile(
                  leading: const Icon(Icons.receipt_long_rounded),
                  title: Text(money(s['amount']), style: const TextStyle(fontWeight: FontWeight.w900)),
                  subtitle: Text('${_date(s['created_at'])} • ${s['orders_count'] ?? 0} بيعة'),
                  onTap: () => showAlinSettlementReceipt(context, {...s, 'status': 'paid'},
                    partyName: widget.account.name, partyRole: 'supplier'),
                )),
              const SizedBox(height: 10),
            ],
            _title('البيعات', Icons.shopping_bag_rounded),
            if (rows.isEmpty) _empty('بعد ما انباع شي من موادك')
            else for (final r in rows) _saleCard(r),
          ],
        ];
      default:
        final out = products.where((p) => _n(p['stock']) <= 0).toList();
        return [
          ContentHero(
            section: ContentSection.supplierHome,
            title: 'هلا ${widget.account.name}',
            tagline: 'بضاعتك بالمتجر وحقك من كل بيعة',
            stats: [
              ContentStat('للتجهيز', n(toPrepare.length), onTap: () => selectTab('orders')),
              ContentStat('باقيلك', m(pending), onTap: () => selectTab('account')),
              ContentStat('انباع', n(_n(data['sold_count'])), onTap: () => selectTab('account')),
            ],
            onRefresh: load,
          ),
          const SizedBox(height: 14),
          if (status.isNotEmpty) ...status
          else ...[
            if (out.isNotEmpty)
              Card(
                color: const Color(0xFFFDECEC),
                child: ListTile(
                  leading: const Icon(Icons.warning_amber_rounded, color: Color(0xFFC43D45)),
                  title: Text('${out.length} مادة خلصانة وما تطلع بالمتجر',
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: const Text('إذا رجعت عندك حدّث العدد'),
                  onTap: () => selectTab('products'),
                ),
              ),
            Row(children: [
              Expanded(child: ContentShortcut(section: ContentSection.supplierOrders,
                label: 'الطلبات', hint: 'جهّزها للمندوب', onTap: () => selectTab('orders'))),
              const SizedBox(width: 10),
              Expanded(child: ContentShortcut(section: ContentSection.supplierProducts,
                label: 'موادي', hint: 'المخزون', onTap: () => selectTab('products'))),
            ]),
            const SizedBox(height: 10),
            ContentShortcut(section: ContentSection.financeSummary, label: 'حسابي',
              hint: 'حقي والتسويات', onTap: () => selectTab('account')),
            const SizedBox(height: 16),
            _title('آخر الطلبات', Icons.bolt_rounded),
            if (openOrders.isEmpty) _empty('ماكو طلبات عليك هسه')
            else _grid([...toPrepare, ...openOrders.where((o) => !_waiting(o))]
                .take(4).map(_orderCard).toList(), wide),
          ],
        ];
    }
  }

  Widget _title(String text, IconData icon) => Padding(
    padding: const EdgeInsets.only(bottom: 8, top: 4),
    child: Row(children: [
      Icon(icon, size: 20, color: ident.accent),
      const SizedBox(width: 6),
      Text(text, style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w900, color: ident.deep)),
    ]),
  );

  static String _date(dynamic v) {
    final d = DateTime.tryParse('${v ?? ''}')?.toLocal();
    return d == null ? '' : '${d.year}/${d.month}/${d.day}';
  }

  static String _stage(String status) => switch (status) {
    'new' || 'pending_admin' => 'جديد',
    'assigned' => 'انطى لمندوب',
    'accepted' => 'المندوب جاي',
    'picked_up' => 'المندوب استلمه',
    'out_for_delivery' => 'بالطريق للطالب',
    'processing' || 'printing' => 'قيد التجهيز',
    'ready' => 'جاهز',
    _ => status,
  };

  Widget _orderCard(Map<String, dynamic> o) {
    final id = ContentIdentity.of(ContentSection.supplierOrders);
    final status = '${o['status']}';
    final taken = _taken(o);
    final mark = taken ? '' : _mark(o);
    final note = '${o['supplier_note'] ?? ''}'.trim();
    final saving = savingOrders.contains('${o['id']}');
    final variant = '${o['product_variant_name'] ?? ''}'.trim();
    final courier = '${o['courier_name'] ?? ''}'.trim();
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: id.accent.withValues(alpha: .18)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Row(children: [
          Container(
            width: 52, height: 52,
            decoration: BoxDecoration(color: id.soft, borderRadius: BorderRadius.circular(14)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('${orderPieces(o).round()}', style: TextStyle(
                fontWeight: FontWeight.w900, fontSize: 18, height: 1.1, color: id.deep)),
              Text('قطعة', style: TextStyle(fontSize: 10.5, color: id.deep)),
            ]),
          ),
          const SizedBox(width: 11),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${o['title'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
            if (variant.isNotEmpty && variant != 'null')
              Text(variant, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
            Text('${o['order_number'] ?? ''} • ${_date(o['created_at'])}',
              style: const TextStyle(fontSize: 12, color: BusinessBrand.muted)),
            if (courier.isNotEmpty && courier != 'null')
              Text('المندوب: $courier', style: const TextStyle(fontSize: 12.5)),
          ])),
          const SizedBox(width: 8),
          ContentStatusPill(
            taken || mark == 'ready' ? 'published' : mark == 'unavailable' ? 'rejected' : 'pending',
            label: mark == 'ready' ? 'جهّزته' : mark == 'unavailable' ? 'ما موجود' : _stage(status),
          ),
        ]),
          if (mark == 'unavailable') Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('الإدارة تتصل بالطالب${note.isEmpty || note == 'null' ? '' : ' • $note'}',
              style: const TextStyle(fontSize: 13, color: Color(0xFFC43D45), fontWeight: FontWeight.w700)),
          ),
          if (!taken) Padding(
            padding: const EdgeInsets.only(top: 10),
            child: saving
                ? const Center(child: SizedBox(width: 26, height: 26,
                    child: CircularProgressIndicator(strokeWidth: 2.5)))
                : mark.isEmpty
                ? Row(children: [
                    Expanded(flex: 3, child: FilledButton.icon(
                      onPressed: () => markOrder(o, 'ready'),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF1B7F4B), foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(46)),
                      icon: const Icon(Icons.check_rounded, size: 20),
                      label: const Text('جهّزته', maxLines: 1),
                    )),
                    const SizedBox(width: 8),
                    Expanded(flex: 3, child: OutlinedButton(
                      onPressed: () => reportUnavailable(o),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFC43D45),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        minimumSize: const Size.fromHeight(46)),
                      child: const FittedBox(child: Text('ما موجود عندي', maxLines: 1)),
                    )),
                  ])
                : Align(alignment: AlignmentDirectional.centerStart, child: TextButton.icon(
                    onPressed: () => markOrder(o, null),
                    icon: const Icon(Icons.undo_rounded, size: 18),
                    label: const Text('رجّعه للتجهيز'),
                  )),
          ),
        ]),
      ),
    );
  }

  Widget _proposalCard(Map<String, dynamic> p) {
    final id = ContentIdentity.of(ContentSection.supplierProducts);
    final status = '${p['status']}';
    final note = '${p['admin_note'] ?? ''}'.trim();
    final images = p['images'] is List ? p['images'] as List : const [];
    final url = images.isEmpty ? '' : StoreImageUploader.publicUrl(
      widget.repository.client, images.first, thumb: true);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: id.accent.withValues(alpha: .18)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Container(
              width: 52, height: 52,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(color: id.soft, borderRadius: BorderRadius.circular(14)),
              child: url.isEmpty
                  ? Icon(Icons.inventory_2_rounded, color: id.accent)
                  : Image.network(url, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Icon(Icons.inventory_2_rounded, color: id.accent)),
            ),
            const SizedBox(width: 11),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${p['name']}', maxLines: 2, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
              Text('${money(p['price'])} • ${_n(p['stock']).round()} قطعة',
                style: const TextStyle(fontSize: 12.5, color: BusinessBrand.muted)),
            ])),
            const SizedBox(width: 8),
            ContentStatusPill(
              status == 'approved' ? 'published' : status == 'rejected' ? 'rejected' : 'pending',
              label: status == 'approved' ? 'انقبلت' : status == 'rejected' ? 'ما انقبلت' : 'تنتظر الإدارة',
            ),
          ]),
          if (status == 'rejected' && note.isNotEmpty && note != 'null')
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('السبب: $note', style: const TextStyle(fontSize: 13, color: Color(0xFFC43D45),
                fontWeight: FontWeight.w700)),
            ),
          if (status == 'pending')
            Align(alignment: AlignmentDirectional.centerStart, child: TextButton.icon(
              onPressed: () => cancelProposal(p),
              icon: const Icon(Icons.undo_rounded, size: 18),
              label: const Text('اسحبها'),
            )),
        ]),
      ),
    );
  }

  Widget _productCard(Map<String, dynamic> p) {
    final id = ContentIdentity.of(ContentSection.supplierProducts);
    final stock = _n(p['stock']);
    final low = stock > 0 && stock <= _n(p['low_stock_limit']);
    final saving = savingStock.contains('${p['id']}');
    final price = _n(p['sale_price']) > 0 ? _n(p['sale_price']) : _n(p['price']);
    final share = (price * _n(p['supplier_share_percent']) / 100).round();
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: id.accent.withValues(alpha: .18)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${p['name'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
              Text('سعره بالمتجر ${money(price)} • حقك ${money(share)}',
                style: const TextStyle(fontSize: 12.5, color: BusinessBrand.muted)),
            ])),
            ContentStatusPill(
              stock <= 0 ? 'rejected' : low ? 'pending' : 'published',
              label: stock <= 0 ? 'خلصانة' : low ? 'قليلة' : 'موجودة',
            ),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            IconButton.filledTonal(
              onPressed: saving || stock <= 0 ? null : () => setStock(p, stock - 1),
              icon: const Icon(Icons.remove_rounded),
            ),
            Expanded(child: InkWell(
              onTap: saving ? null : () => editStock(p),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(children: [
                  saving
                      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                      : Text('${stock.toInt()}', style: TextStyle(
                          fontWeight: FontWeight.w900, fontSize: 20, color: id.deep)),
                  const Text('قطعة عندك', style: TextStyle(fontSize: 11.5, color: BusinessBrand.muted)),
                ]),
              ),
            )),
            IconButton.filledTonal(
              onPressed: saving ? null : () => setStock(p, stock + 1),
              icon: const Icon(Icons.add_rounded),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              onPressed: saving || stock <= 0 ? null : () => setStock(p, 0),
              style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFC43D45)),
              child: const Text('خلصت'),
            ),
          ]),
        ]),
      ),
    );
  }

  Widget _saleCard(Map<String, dynamic> r) {
    final paid = '${r['status']}' == 'settled';
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text('${r['title'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text('${orderPieces(r).round()} قطعة • ${_date(r['created_at'])}'),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(money(r['amount']), style: const TextStyle(fontWeight: FontWeight.w900)),
            ContentStatusPill(paid ? 'published' : 'pending', label: paid ? 'استلمته' : 'باقيلك'),
          ],
        ),
      ),
    );
  }
}
