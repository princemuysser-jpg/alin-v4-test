import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/business_format.dart';
import '../core/library_flow.dart';
import '../data/business_finance_repository.dart';
import '../data/business_repository.dart';
import '../data/library_print_repository.dart';
import '../models/business_account.dart';
import '../widgets/admin_ui.dart';
import '../widgets/business_brand.dart';
import '../widgets/business_role_navigation.dart';
import '../widgets/library_order_card.dart';
import '../widgets/alin_receipt_template.dart';
import 'library_booklet_preview_screen.dart';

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
    if (filter == 'ready') {
      return orders.where((o) => '${o['status']}' == 'ready').toList();
    }
    if (filter == 'completed') return orders.where(isDone).toList();
    if (filter == 'all') return orders;
    return orders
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

    return Scaffold(
      drawer: BusinessRoleNavigationDrawer(
        repository: widget.repository,
        account: widget.account,
        onLogout: widget.onLogout,
      ),
      appBar: AppBar(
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
      ),
      body: LayoutBuilder(
        builder: (context, pageConstraints) {
          final pageWidth = pageConstraints.maxWidth;
          final desktop = pageWidth >= 980;
          final tablet = pageWidth >= 650;
          final horizontalPadding = desktop
              ? ((pageWidth - 1180) / 2).clamp(20.0, 120.0)
              : tablet
              ? 20.0
              : 12.0;
          return RefreshIndicator(
            onRefresh: load,
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                16,
                horizontalPadding,
                96,
              ),
              children: [
                _summary(
                  isOpen: isOpen,
                  newCount: newCount,
                  preparing: preparingOnly,
                  ready: ready,
                  deliveredToday: deliveredToday,
                  profit: profit,
                  settled: settled,
                  wide: desktop,
                ),
                const SizedBox(height: 14),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final f in [
                        ('work', 'للتجهيز ($preparing)'),
                        ('ready', 'جاهز ($ready)'),
                        ('completed', 'مسلّم'),
                        ('all', 'الكل'),
                      ])
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 6),
                          child: ChoiceChip(
                            label: Text(f.$2),
                            selected: filter == f.$1,
                            onSelected: (_) => setState(() => filter = f.$1),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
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
                          Text(error!),
                          const SizedBox(height: 8),
                          OutlinedButton(
                            onPressed: load,
                            child: const Text('إعادة المحاولة'),
                          ),
                        ],
                      ),
                    ),
                  )
                else if (visibleOrders.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: Text('لا توجد طلبات في هذا القسم')),
                    ),
                  )
                else
                  ...visibleOrders.map(orderCard),
                const SizedBox(height: 18),
                const Text(
                  'آخر التسويات',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 8),
                if (settlements.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(18),
                      child: Text('لا توجد تسويات مسجلة بعد.'),
                    ),
                  )
                else
                  ...settlements
                      .take(5)
                      .map(
                        (s) => Card(
                          child: ListTile(
                            leading: const CircleAvatar(
                              child: Icon(Icons.receipt_long_rounded),
                            ),
                            title: Text('${s['receipt_number'] ?? s['id']}'),
                            subtitle: Text(
                              '${s['payment_method'] == 'transfer' ? 'تحويل' : 'نقدي'} • '
                              '${'${s['status']}' == 'reversed' ? 'ملغي' : 'مسجّل'} • '
                              '${'${s['created_at'] ?? ''}'.length >= 10 ? '${s['created_at']}'.substring(0, 10) : ''}',
                            ),
                            trailing: Text(
                              money(s['amount']),
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                              ),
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
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _runStep(Map<String, dynamic> order, LibraryStep step) async {
    if (step.finishes) {
      final paid = '${order['payment_status']}' == 'paid';
      final ok = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('تأكيد التسليم'),
          content: Text(
            paid
                ? 'سلّمت ${order['title'] ?? 'الطلب'} للطالب ${order['student_name'] ?? ''}؟'
                : 'سلّمت ${order['title'] ?? 'الطلب'} للطالب ${order['student_name'] ?? ''} '
                      'واستلمت منه ${money(order['total'])}؟',
            style: const TextStyle(height: 1.6),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('لا، بعد'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('نعم، سلّمته'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    await transition(order, step.nextStatus);
  }

  Future<void> _call(String phone) async {
    final clean = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (clean.isEmpty) return;
    await launchUrl(Uri.parse('tel:$clean'));
  }

  Widget _summary({
    required bool isOpen,
    required int newCount,
    required int preparing,
    required int ready,
    required int deliveredToday,
    required num profit,
    required num settled,
    required bool wide,
  }) {
    final owed = finance == null
        ? null
        : number(finance!['remaining'] ?? finance!['debt_total']);
    Widget count(String label, int value, Color color, String target) =>
        AdminUi.stat(
          label: label,
          hint: '',
          accent: color,
          onTap: () => setState(() => filter = target),
          value: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              BusinessFormat.grouped(value),
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: BusinessBrand.ink,
              ),
            ),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'هلا ${widget.account.name}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: wide ? 26 : 22,
                  fontWeight: FontWeight.w800,
                  color: BusinessBrand.ink,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        AdminUi.panel(
          child: SwitchListTile(
            value: isOpen,
            onChanged: setOpen,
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
        const SizedBox(height: 12),
        AdminUi.stats(
          [
            count('جديدة', newCount, AdminUi.amber, 'work'),
            count('قيد التجهيز', preparing, AdminUi.blue, 'work'),
            count('جاهزة', ready, BusinessBrand.teal, 'ready'),
            count('سلّمت اليوم', deliveredToday, BusinessBrand.muted, 'completed'),
          ],
          wide: true,
          compact: true,
        ),
        const SizedBox(height: 12),
        AdminUi.panel(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profitLabel,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      AdminUi.amount(profit, size: 21, color: AdminUi.tealText),
                      const Text(
                        'من الطلبات المسلّمة',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: BusinessBrand.muted,
                        ),
                      ),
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
                            const Text(
                              'سلّمت للإدارة',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            AdminUi.amount(settled, size: 21),
                            const Text(
                              'مجموع السندات',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: BusinessBrand.muted,
                              ),
                            ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'بذمتك للإدارة',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            AdminUi.amount(
                              owed,
                              size: 21,
                              color: AdminUi.redText,
                            ),
                            const Text(
                              'فلوس استلمتها وبعدك ما سلمتها',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: BusinessBrand.muted,
                              ),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
      ],
    );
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
      ),
    );
  }

}
