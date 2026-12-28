import 'package:flutter/material.dart';

import '../core/business_format.dart';
import '../core/pack_pricing.dart';
import '../core/supplier_closure.dart';
import '../data/business_repository.dart';
import '../data/business_supplier_repository.dart';
import '../widgets/alin_receipt_template.dart';
import '../widgets/business_brand.dart';
import '../widgets/content_identity.dart';
import '../widgets/supplier_closure_card.dart';
import 'supplier_statement_screen.dart';

/// Stationery suppliers: what each is owed for sold items, and settling it.
class AdminSuppliersScreen extends StatefulWidget {
  final BusinessRepository repository;

  /// Opens this supplier's details right away.
  final String? focusId;

  const AdminSuppliersScreen({super.key, required this.repository, this.focusId});

  @override
  State<AdminSuppliersScreen> createState() => _AdminSuppliersScreenState();
}

class _AdminSuppliersScreenState extends State<AdminSuppliersScreen> {
  List<Map<String, dynamic>> suppliers = [];
  Map<String, SupplierClosure> closures = {};
  bool loading = true;
  String? error;
  bool _focused = false;

  static num _n(dynamic v) => num.tryParse('${v ?? ''}') ?? 0;
  static String money(dynamic v) => BusinessFormat.money(_n(v));

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final rows = await widget.repository.adminSupplierBalances();
      var closed = <String, SupplierClosure>{};
      try {
        closed = {
          for (final c in await widget.repository.supplierClosures()) c.supplierId: c,
        };
      } catch (_) {
        // Before database step 043.
      }
      if (!mounted) return;
      setState(() {
        suppliers = rows;
        closures = closed;
        loading = false;
      });
      final focus = widget.focusId;
      if (!_focused && focus != null) {
        _focused = true;
        final s = rows.where((r) => '${r['id']}' == focus).firstOrNull;
        if (s != null) await openSupplier(s);
      }
    } catch (e) {
      if (!mounted) return;
      final text = '$e';
      setState(() {
        loading = false;
        error = text.contains('alin_admin_supplier_balances')
            ? 'لازم تشغّل ملف قاعدة البيانات 038 أول'
            : text.replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> openSupplier(Map<String, dynamic> s) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => _SupplierDetails(repository: widget.repository, supplier: s),
    ));
    await load();
  }

  @override
  Widget build(BuildContext context) {
    final id = ContentIdentity.of(ContentSection.supplierHome);
    final pending = suppliers.fold<num>(0, (s, r) => s + _n(r['pending']));
    final settled = suppliers.fold<num>(0, (s, r) => s + _n(r['settled']));
    return Theme(
      data: id.theme(Theme.of(context)),
      child: Scaffold(
        appBar: AppBar(title: const Text('حسابات الموردين')),
        body: RefreshIndicator(
          onRefresh: load,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Center(child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  ContentHero(
                    section: ContentSection.supplierHome,
                    title: 'حسابات الموردين',
                    tagline: 'حق كل مورّد من المواد اللي انباعت، وتسويتها',
                    stats: [
                      ContentStat('الموردون', loading ? '…' : '${suppliers.length}'),
                      ContentStat('باقي إلهم', loading ? '…' : money(pending)),
                      ContentStat('انسدد', loading ? '…' : money(settled)),
                    ],
                    onRefresh: load,
                  ),
                  const SizedBox(height: 14),
                  if (loading)
                    const Padding(padding: EdgeInsets.all(36),
                      child: Center(child: CircularProgressIndicator()))
                  else if (error != null)
                    Card(child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Text(error!, textAlign: TextAlign.center),
                    ))
                  else if (suppliers.isEmpty)
                    const Card(child: Padding(
                      padding: EdgeInsets.all(22),
                      child: Text(
                        'ماكو موردين بعد. سوّي حساب من «إضافة حساب» واختار نوعه «مورّد قرطاسية»، وبعدها اربط موادّه بيه من صفحة المنتجات.',
                        textAlign: TextAlign.center, style: TextStyle(height: 1.6)),
                    ))
                  else
                    for (final s in suppliers)
                      Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          leading: CircleAvatar(
                            backgroundColor: id.soft,
                            child: Icon(Icons.storefront_rounded, color: id.accent),
                          ),
                          title: Text('${s['name'] ?? 'مورّد'}',
                            style: const TextStyle(fontWeight: FontWeight.w900)),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${s['products_count'] ?? 0} مادة • انباع ${s['sold_count'] ?? 0}'
                                '${_n(s['pending_count']) > 0 ? ' • ${s['pending_count']} غير مسدد' : ''}'),
                              if (closures['${s['id']}'] case final c?)
                                Text(c.label, style: const TextStyle(
                                  color: Color(0xFFC43D45), fontWeight: FontWeight.w800)),
                            ],
                          ),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(money(s['pending']), style: TextStyle(
                                fontWeight: FontWeight.w900,
                                color: _n(s['pending']) > 0 ? const Color(0xFF9E2731) : BusinessBrand.muted)),
                              const Text('باقي إله', style: TextStyle(fontSize: 11.5, color: BusinessBrand.muted)),
                            ],
                          ),
                          onTap: () => openSupplier(s),
                        ),
                      ),
                ]),
              )),
            ],
          ),
        ),
      ),
    );
  }
}

class _SupplierDetails extends StatefulWidget {
  final BusinessRepository repository;
  final Map<String, dynamic> supplier;

  const _SupplierDetails({required this.repository, required this.supplier});

  @override
  State<_SupplierDetails> createState() => _SupplierDetailsState();
}

class _SupplierDetailsState extends State<_SupplierDetails> {
  List<Map<String, dynamic>> rows = [];
  List<Map<String, dynamic>> settlements = [];
  bool loading = true;
  bool busy = false;
  bool closureReady = false;
  bool savingClosure = false;
  SupplierClosure? closure;
  String? error;

  static num _n(dynamic v) => num.tryParse('${v ?? ''}') ?? 0;
  static String money(dynamic v) => BusinessFormat.money(_n(v));
  String get supplierId => '${widget.supplier['id']}';
  String get supplierName => '${widget.supplier['name'] ?? 'مورّد'}';

  List<Map<String, dynamic>> _list(dynamic raw) => raw is List
      ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : [];

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      loadClosure();
      final data = await widget.repository.adminSupplierRows(supplierId);
      if (!mounted) return;
      setState(() {
        rows = _list(data['rows']);
        settlements = _list(data['settlements']);
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        error = '$e'.replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> loadClosure() async {
    try {
      final all = await widget.repository.supplierClosures();
      if (!mounted) return;
      setState(() {
        closureReady = true;
        closure = all.where((c) => c.supplierId == supplierId).firstOrNull;
      });
    } catch (_) {
      // Before database step 043.
    }
  }

  Future<void> closeShop() async {
    final answer = await askSupplierClosure(context);
    if (answer != null) await _setClosed(answer.$1, answer.$2);
  }

  Future<void> _setClosed(DateTime? reopenOn, [String note = '']) async {
    setState(() => savingClosure = true);
    String message;
    try {
      await widget.repository.supplierSetClosed(reopenOn, note: note, supplierId: supplierId);
      await loadClosure();
      message = reopenOn == null ? 'انفتح ورجعت موادّه للمتجر' : 'انسد وبلّغنا المورّد';
    } catch (e) {
      message = supplierErrorText(e);
    }
    if (!mounted) return;
    setState(() => savingClosure = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  num get pending => rows
      .where((r) => '${r['status']}' == 'pending')
      .fold<num>(0, (s, r) => s + _n(r['amount']));

  Future<void> settle() async {
    final count = rows.where((r) => '${r['status']}' == 'pending').length;
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تسوية حساب المورّد'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('راح تسجّل إنك سلّمت $supplierName مبلغ ${money(pending)} عن $count بيعة.',
            style: const TextStyle(height: 1.6)),
          const SizedBox(height: 10),
          TextField(controller: note,
            decoration: const InputDecoration(labelText: 'ملاحظة (اختياري)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('نعم، سلّمته')),
        ],
      ),
    );
    final text = note.text;
    note.dispose();
    if (ok != true) return;
    setState(() => busy = true);
    try {
      final result = await widget.repository.adminSettleSupplier(supplierId, note: text);
      if (!mounted) return;
      await load();
      if (!mounted) return;
      await showAlinSettlementReceipt(context, {
        'id': result['settlement_id'],
        'amount': result['amount'],
        'note': text,
        'status': 'paid',
        'created_at': result['created_at'] ?? DateTime.now().toIso8601String(),
      }, partyName: supplierName, partyRole: 'supplier');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e'.replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = ContentIdentity.of(ContentSection.supplierHome);
    final settled = rows
        .where((r) => '${r['status']}' == 'settled')
        .fold<num>(0, (s, r) => s + _n(r['amount']));
    return Theme(
      data: id.theme(Theme.of(context)),
      child: Scaffold(
        appBar: AppBar(
          title: Text(supplierName),
          actions: [
            TextButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => SupplierStatementScreen(
                  repository: widget.repository,
                  supplierName: supplierName,
                  supplierId: supplierId,
                ),
              )),
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              icon: const Icon(Icons.print_rounded),
              label: const Text('كشف حساب'),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: load,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Center(child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  ContentHero(
                    section: ContentSection.supplierHome,
                    title: supplierName,
                    tagline: 'حقه من المواد اللي انباعت',
                    stats: [
                      ContentStat('باقي إله', loading ? '…' : money(pending)),
                      ContentStat('انسدد', loading ? '…' : money(settled)),
                      ContentStat('البيعات', loading ? '…' : '${rows.length}'),
                    ],
                    actionLabel: pending > 0 ? 'تسوية' : null,
                    actionIcon: Icons.payments_rounded,
                    onAction: pending > 0 && !busy ? settle : null,
                    onRefresh: load,
                  ),
                  const SizedBox(height: 14),
                  if (closureReady)
                    SupplierClosureCard(closure: closure, busy: savingClosure, forManager: true,
                      onClose: closeShop, onOpen: () => _setClosed(null)),
                  if (loading)
                    const Padding(padding: EdgeInsets.all(36),
                      child: Center(child: CircularProgressIndicator()))
                  else if (error != null)
                    Card(child: Padding(padding: const EdgeInsets.all(18),
                      child: Text(error!, textAlign: TextAlign.center)))
                  else ...[
                    if (settlements.isNotEmpty) ...[
                      const _Title('التسويات', Icons.receipt_long_rounded),
                      for (final s in settlements)
                        Card(child: ListTile(
                          leading: const Icon(Icons.receipt_long_rounded),
                          title: Text(money(s['amount']),
                            style: const TextStyle(fontWeight: FontWeight.w900)),
                          subtitle: Text('${_date(s['created_at'])} • ${s['orders_count'] ?? 0} بيعة'
                            '${'${s['note'] ?? ''}'.trim().isEmpty ? '' : ' • ${s['note']}'}'),
                          onTap: () => showAlinSettlementReceipt(context, {...s, 'status': 'paid'},
                            partyName: supplierName, partyRole: 'supplier'),
                        )),
                      const SizedBox(height: 10),
                    ],
                    const _Title('البيعات', Icons.shopping_bag_rounded),
                    if (rows.isEmpty)
                      const Card(child: Padding(padding: EdgeInsets.all(18),
                        child: Text('بعد ما انباع شي من مواده.', textAlign: TextAlign.center)))
                    else
                      for (final r in rows) _SaleRow(r),
                  ],
                ]),
              )),
            ],
          ),
        ),
      ),
    );
  }
}

String _date(dynamic v) {
  final d = DateTime.tryParse('${v ?? ''}')?.toLocal();
  return d == null ? '' : '${d.year}/${d.month}/${d.day}';
}

class _Title extends StatelessWidget {
  final String text;
  final IconData icon;

  const _Title(this.text, this.icon);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8, top: 4),
    child: Row(children: [
      Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
      const SizedBox(width: 6),
      Text(text, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w900)),
    ]),
  );
}

/// One sold item: what was sold, the supplier's share and whether it is paid.
class _SaleRow extends StatelessWidget {
  final Map<String, dynamic> row;

  const _SaleRow(this.row);

  @override
  Widget build(BuildContext context) {
    final paid = '${row['status']}' == 'settled';
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text('${row['title'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text('${row['order_number'] ?? ''} • ${orderPieces(row).round()} قطعة • ${_date(row['created_at'])}'),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(BusinessFormat.money(num.tryParse('${row['amount']}') ?? 0),
              style: const TextStyle(fontWeight: FontWeight.w900)),
            ContentStatusPill(paid ? 'published' : 'pending', label: paid ? 'انسدد' : 'باقي'),
          ],
        ),
      ),
    );
  }
}
