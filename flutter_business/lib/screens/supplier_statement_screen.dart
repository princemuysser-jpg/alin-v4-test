import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../core/business_format.dart';
import '../core/pack_pricing.dart';
import '../core/supplier_statement_pdf.dart';
import '../data/business_repository.dart';
import '../data/business_supplier_repository.dart';
import '../widgets/business_brand.dart';
import '../widgets/content_identity.dart';

/// Statement between two dates, for the supplier himself or for the manager.
class SupplierStatementScreen extends StatefulWidget {
  final BusinessRepository repository;
  final String supplierName;

  /// Set by the manager; null means the signed-in supplier.
  final String? supplierId;

  const SupplierStatementScreen({
    super.key,
    required this.repository,
    required this.supplierName,
    this.supplierId,
  });

  /// Start and end days of a ready-made period, given today.
  static (DateTime?, DateTime?) range(String key, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    return switch (key) {
      'week' => (DateTime(now.year, now.month, now.day - 6), today),
      'month' => (DateTime(now.year, now.month), today),
      'last_month' => (DateTime(now.year, now.month - 1), DateTime(now.year, now.month, 0)),
      _ => (null, null),
    };
  }

  @override
  State<SupplierStatementScreen> createState() => _SupplierStatementScreenState();
}

class _SupplierStatementScreenState extends State<SupplierStatementScreen> {
  static const periods = [
    ('month', 'هالشهر'),
    ('last_month', 'الشهر الفات'),
    ('week', 'آخر 7 أيام'),
    ('all', 'كل الفترة'),
  ];

  String period = 'month';
  DateTime? from;
  DateTime? to;
  Map<String, dynamic> data = {};
  bool loading = true;
  bool printing = false;
  String? error;
  int _request = 0;

  static num _n(dynamic v) => num.tryParse('${v ?? ''}') ?? 0;
  static String money(dynamic v) => BusinessFormat.money(_n(v));

  @override
  void initState() {
    super.initState();
    (from, to) = SupplierStatementScreen.range(period, DateTime.now());
    load();
  }

  Future<void> load() async {
    final request = ++_request;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final next = await widget.repository.supplierStatement(
        from: from, to: to, supplierId: widget.supplierId);
      if (!mounted || request != _request) return;
      setState(() {
        data = next;
        loading = false;
      });
    } catch (e) {
      if (!mounted || request != _request) return;
      setState(() {
        loading = false;
        error = supplierErrorText(e);
      });
    }
  }

  void selectPeriod(String key) {
    period = key;
    (from, to) = SupplierStatementScreen.range(key, DateTime.now());
    load();
  }

  Future<void> pick(bool start) async {
    final now = DateTime.now();
    final value = await showDatePicker(
      context: context,
      initialDate: (start ? from : to) ?? now,
      firstDate: DateTime(2020),
      lastDate: now,
    );
    if (value == null || !mounted) return;
    period = 'custom';
    if (start) {
      from = value;
      if (to != null && value.isAfter(to!)) to = value;
    } else {
      to = value;
      if (from != null && value.isBefore(from!)) from = value;
    }
    load();
  }

  Future<void> printPdf() async {
    setState(() => printing = true);
    try {
      final bytes = await buildSupplierStatementPdf(data,
        supplierName: widget.supplierName, from: from, to: to,
        regular: await PdfGoogleFonts.notoKufiArabicRegular(),
        bold: await PdfGoogleFonts.notoKufiArabicBold());
      await Printing.layoutPdf(name: 'alin-supplier-statement', onLayout: (_) async => bytes);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ما كدرنا نجهز الكشف. تأكد من الإنترنت وعيد المحاولة')));
    } finally {
      if (mounted) setState(() => printing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = ContentIdentity.of(ContentSection.statement);
    final ready = !loading && error == null;
    final own = widget.supplierId == null;
    return Theme(
      data: id.theme(Theme.of(context)),
      child: Scaffold(
        appBar: AppBar(title: const Text('كشف حساب')),
        body: RefreshIndicator(
          onRefresh: load,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Center(child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1000),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                ContentHero(
                  section: ContentSection.statement,
                  title: widget.supplierName,
                  tagline: statementPeriod(from, to),
                  stats: [
                    ContentStat('رصيد سابق', ready ? money(data['opening']) : '…'),
                    ContentStat(own ? 'حقك بالفترة' : 'حقه بالفترة', ready ? money(data['earned']) : '…'),
                    ContentStat(own ? 'استلمت' : 'استلم', ready ? money(data['settled']) : '…'),
                  ],
                  actionLabel: printing ? 'جارٍ التجهيز' : 'اطبع الكشف',
                  actionIcon: Icons.print_rounded,
                  onAction: ready && !printing ? printPdf : null,
                  onRefresh: load,
                ),
                const SizedBox(height: 14),
                _filters(id),
                const SizedBox(height: 12),
                if (loading)
                  const Padding(padding: EdgeInsets.all(36), child: Center(child: CircularProgressIndicator()))
                else if (error != null)
                  Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(children: [
                    Text(error!, textAlign: TextAlign.center),
                    const SizedBox(height: 10),
                    FilledButton(onPressed: load, child: const Text('إعادة المحاولة')),
                  ])))
                else ..._content(id, own),
              ]),
            )),
          ]),
        ),
      ),
    );
  }

  Widget _filters(ContentIdentity id) => Card(child: Padding(
    padding: const EdgeInsets.all(12),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final (key, label) in periods)
          InkWell(
            onTap: () => selectPeriod(key),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: period == key ? id.accent : id.soft,
                borderRadius: BorderRadius.circular(12)),
              child: Text(label, style: TextStyle(fontWeight: FontWeight.w800,
                color: period == key ? Colors.white : id.deep)),
            ),
          ),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        for (final start in const [true, false]) ...[
          Expanded(child: OutlinedButton.icon(
            onPressed: () => pick(start),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46),
              padding: const EdgeInsets.symmetric(horizontal: 8)),
            icon: const Icon(Icons.event_rounded, size: 18),
            label: FittedBox(child: Text(start
                ? 'من ${from == null ? 'البداية' : statementDay(from)}'
                : 'إلى ${to == null ? 'اليوم' : statementDay(to)}', maxLines: 1)),
          )),
          if (start) const SizedBox(width: 10),
        ],
      ]),
    ]),
  ));

  List<Widget> _content(ContentIdentity id, bool own) {
    final rows = statementRows(data['rows']).reversed.toList();
    final settlements = statementRows(data['settlements']).reversed.toList();
    return [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        decoration: BoxDecoration(color: id.soft, borderRadius: BorderRadius.circular(16),
          border: Border.all(color: id.accent.withValues(alpha: .3))),
        child: Row(children: [
          Expanded(child: Text(own ? 'الباقي إلك بنهاية الفترة' : 'الباقي إله بنهاية الفترة',
            style: TextStyle(fontWeight: FontWeight.w800, color: id.deep))),
          Text(money(data['closing']), style: TextStyle(
            fontSize: 19, fontWeight: FontWeight.w900, color: id.deep)),
        ]),
      ),
      if (data['truncated'] == true)
        const Padding(padding: EdgeInsets.only(top: 8), child: Text(
          'الفترة طويلة وبيها أكثر من 2000 بيعة. اختار فترة أقصر حتى تطلع كلها.',
          style: TextStyle(color: Color(0xFFC43D45), fontWeight: FontWeight.w700))),
      const SizedBox(height: 14),
      if (settlements.isNotEmpty) ...[
        _title('المبالغ المستلمة', Icons.payments_rounded, id),
        for (final s in settlements)
          Card(margin: const EdgeInsets.only(bottom: 8), child: ListTile(
            title: Text(money(s['amount']), style: const TextStyle(fontWeight: FontWeight.w900)),
            subtitle: Text('${statementDay(s['created_at'])} • عن ${s['orders_count'] ?? 0} بيعة'),
          )),
        const SizedBox(height: 8),
      ],
      _title('البيعات (${data['sales_count'] ?? rows.length})', Icons.shopping_bag_rounded, id),
      if (rows.isEmpty)
        const Card(child: Padding(padding: EdgeInsets.all(22),
          child: Text('ماكو بيعات بهذي الفترة', textAlign: TextAlign.center)))
      else ...[
        for (final r in rows.take(100))
          Card(margin: const EdgeInsets.only(bottom: 8), child: ListTile(
            title: Text('${r['title'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text('${orderPieces(r).round()} قطعة • ${statementDay(r['created_at'])}'),
            trailing: Text(money(r['amount']),
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5)),
          )),
        if (rows.length > 100)
          const Padding(padding: EdgeInsets.all(8), child: Text(
            'هنا آخر 100 بيعة، والباقي يطلع بالكشف المطبوع.',
            textAlign: TextAlign.center, style: TextStyle(color: BusinessBrand.muted))),
      ],
    ];
  }

  Widget _title(String text, IconData icon, ContentIdentity id) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(children: [
      Icon(icon, size: 20, color: id.accent),
      const SizedBox(width: 6),
      Text(text, style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w900, color: id.deep)),
    ]),
  );
}
