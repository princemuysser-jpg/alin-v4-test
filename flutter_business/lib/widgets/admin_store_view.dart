import 'package:flutter/material.dart';

import '../core/business_finance_parties.dart';
import '../core/business_format.dart';
import 'admin_ui.dart';
import 'business_brand.dart';
import 'content_identity.dart';

/// Manager store: booklets with price, platform share and copies sold,
/// what needs review, and products that are running out.
class AdminStoreView extends StatefulWidget {
  final List<Map<String, dynamic>> booklets;
  final List<Map<String, dynamic>> products;
  final List<Map<String, dynamic>> lowStock;
  final Map<String, num> copiesSold;
  final String Function(String teacherId) teacherName;
  final VoidCallback onAddBooklet;
  final VoidCallback onManageBooklets;
  final VoidCallback onManageProducts;
  final VoidCallback onManageCategories;
  final VoidCallback onManageBanners;

  const AdminStoreView({
    super.key,
    required this.booklets,
    required this.products,
    required this.lowStock,
    required this.copiesSold,
    required this.teacherName,
    required this.onAddBooklet,
    required this.onManageBooklets,
    required this.onManageProducts,
    required this.onManageCategories,
    required this.onManageBanners,
  });

  @override
  State<AdminStoreView> createState() => _AdminStoreViewState();
}

class _AdminStoreViewState extends State<AdminStoreView> {
  String filter = 'all';
  String search = '';
  bool showAll = false;
  final TextEditingController searchController = TextEditingController();

  static const pageSize = 25;

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> get live =>
      widget.booklets.where((b) => b['deleted_at'] == null).toList();

  String _status(Map<String, dynamic> b) =>
      BusinessFinanceParties.bookletStatus(b);

  num _sold(Map<String, dynamic> b) => widget.copiesSold['${b['id']}'] ?? 0;

  List<Map<String, dynamic>> get visible {
    final query = search.trim().toLowerCase();
    final rows = live.where((b) {
      if (filter != 'all' && _status(b) != filter) return false;
      if (query.isEmpty) return true;
      return [
        '${b['title'] ?? ''}',
        '${b['subject'] ?? ''}',
        '${b['grade'] ?? ''}',
        widget.teacherName('${b['teacher_id'] ?? ''}'),
      ].join(' ').toLowerCase().contains(query);
    }).toList();
    rows.sort((a, b) {
      final ra = _status(a) == 'review' ? 0 : 1;
      final rb = _status(b) == 'review' ? 0 : 1;
      if (ra != rb) return ra.compareTo(rb);
      return _sold(b).compareTo(_sold(a));
    });
    return rows;
  }

  Color _statusColor(String status) => switch (status) {
    'review' => AdminUi.amber,
    'published' => BusinessBrand.teal,
    'rejected' => BusinessBrand.danger,
    _ => BusinessBrand.muted,
  };

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 900;
      final gap = wide ? 22.0 : 14.0;
      final booklets = live;
      final published = booklets.where((b) => _status(b) == 'published').length;
      final review = booklets.where((b) => _status(b) == 'review').length;
      final copies = widget.copiesSold.values.fold<num>(0, (s, v) => s + v);
      return AdminUi.page(
        wide: wide,
        children: [
          ContentHero(
            section: ContentSection.overview,
            title: 'المتجر والمحتوى',
            tagline: 'الملازم والمنتجات وشنو يحتاج انتباهك',
            stats: [
              ContentStat('ملازم منشورة', BusinessFormat.grouped(published)),
              ContentStat(
                'تنتظر مراجعتك',
                BusinessFormat.grouped(review),
                onTap: review == 0
                    ? null
                    : () => setState(() {
                        filter = 'review';
                        showAll = false;
                      }),
              ),
              ContentStat('نسخ مباعة', BusinessFormat.grouped(copies)),
            ],
            actionLabel: 'ملزمة جديدة',
            onAction: widget.onAddBooklet,
          ),
          SizedBox(height: gap),
          LayoutBuilder(
            builder: (context, c) {
              final columns = c.maxWidth >= 900 ? 4 : 2;
              final w = (c.maxWidth - 10 * (columns - 1)) / columns;
              final items = [
                ContentShortcut(
                  section: ContentSection.booklets,
                  label: 'الملازم',
                  hint: '${BusinessFormat.grouped(booklets.length)} ملزمة',
                  onTap: widget.onManageBooklets,
                ),
                ContentShortcut(
                  section: ContentSection.products,
                  label: 'المنتجات',
                  hint: '${BusinessFormat.grouped(widget.products.length)} منتج',
                  onTap: widget.onManageProducts,
                ),
                ContentShortcut(
                  section: ContentSection.categories,
                  label: 'الأقسام',
                  hint: 'الترتيب والشعب',
                  onTap: widget.onManageCategories,
                ),
                ContentShortcut(
                  section: ContentSection.banners,
                  label: 'الإعلانات',
                  hint: 'واجهة المتجر',
                  onTap: widget.onManageBanners,
                ),
              ];
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [for (final i in items) SizedBox(width: w, child: i)],
              );
            },
          ),
          SizedBox(height: gap),
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 5, child: _bookletPanel(wide: true)),
                SizedBox(width: gap),
                Expanded(flex: 2, child: _sidePanels()),
              ],
            )
          else ...[
            _bookletPanel(wide: false),
            SizedBox(height: gap),
            _sidePanels(),
          ],
        ],
      );
    },
  );

  Widget _bookletPanel({required bool wide}) {
    final rows = visible;
    final shown = showAll ? rows : rows.take(pageSize).toList();
    return AdminUi.panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminUi.panelTitle(
            'الملازم',
            trailing: TextButton(
              onPressed: widget.onManageBooklets,
              child: const Text('إدارة الملازم'),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            child: TextField(
              controller: searchController,
              onChanged: (v) => setState(() {
                search = v;
                showAll = false;
              }),
              decoration: InputDecoration(
                isDense: true,
                hintText: 'ابحث بالاسم أو المدرس أو المادة',
                prefixIcon: const Icon(Icons.search_rounded),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            child: Row(
              children: [
                for (final entry in const [
                  ('all', 'الكل'),
                  ('review', 'تنتظر مراجعتك'),
                  ('published', 'منشورة'),
                  ('draft', 'مسودة'),
                  ('hidden', 'مخفية'),
                ])
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: ChoiceChip(
                      label: Text(entry.$2),
                      selected: filter == entry.$1,
                      onSelected: (_) => setState(() {
                        filter = entry.$1;
                        showAll = false;
                      }),
                    ),
                  ),
              ],
            ),
          ),
          if (wide) _tableHeader(),
          if (rows.isEmpty)
            AdminUi.empty('ماكو ملازم مطابقة', icon: Icons.menu_book_outlined),
          for (final b in shown) wide ? _tableRow(b) : _card(b),
          if (rows.length > pageSize)
            Padding(
              padding: const EdgeInsets.all(8),
              child: TextButton(
                onPressed: () => setState(() => showAll = !showAll),
                child: Text(showAll ? 'عرض أقل' : 'عرض الكل (${rows.length})'),
              ),
            ),
        ],
      ),
    );
  }

  static const _headStyle = TextStyle(
    fontSize: 12.5,
    fontWeight: FontWeight.w700,
    color: BusinessBrand.muted,
  );

  Widget _tableHeader() => Container(
    color: BusinessBrand.runtimeBackground,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: const Row(
      children: [
        Expanded(flex: 4, child: Text('الملزمة', style: _headStyle)),
        Expanded(flex: 2, child: Text('السعر', style: _headStyle)),
        Expanded(flex: 2, child: Text('حصتك بالنسخة', style: _headStyle)),
        Expanded(flex: 1, child: Text('المباع', style: _headStyle)),
        Expanded(flex: 2, child: Text('الحالة', style: _headStyle)),
        SizedBox(width: 104),
      ],
    ),
  );

  String _subtitle(Map<String, dynamic> b) {
    final teacher = widget.teacherName('${b['teacher_id'] ?? ''}');
    return [
      if (teacher.isNotEmpty) teacher,
      for (final key in const ['subject', 'grade'])
        if ('${b[key] ?? ''}'.trim().isNotEmpty && '${b[key]}' != 'null')
          '${b[key]}',
    ].join(' · ');
  }

  Widget _action(Map<String, dynamic> b) {
    final review = _status(b) == 'review';
    return SizedBox(
      width: 104,
      child: review
          ? FilledButton.tonal(
              onPressed: widget.onManageBooklets,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              child: const Text('راجعها', maxLines: 1),
            )
          : TextButton(
              onPressed: widget.onManageBooklets,
              child: const Text('تعديل', maxLines: 1),
            ),
    );
  }

  Widget _tableRow(Map<String, dynamic> b) {
    final status = _status(b);
    return Container(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: BusinessBrand.border)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${b['title'] ?? 'ملزمة'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: BusinessBrand.ink,
                  ),
                ),
                Text(
                  _subtitle(b),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: BusinessBrand.muted,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: AdminUi.amount(
              BusinessFinanceParties.number(b['price']),
              size: 15,
            ),
          ),
          Expanded(
            flex: 2,
            child: AdminUi.amount(
              BusinessFinanceParties.platformShare(b),
              size: 15,
              color: AdminUi.tealText,
            ),
          ),
          Expanded(
            flex: 1,
            child: Text(
              BusinessFormat.grouped(_sold(b)),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          Expanded(
            flex: 2,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: AdminUi.pill(
                BusinessFinanceParties.bookletStatusLabel(status),
                _statusColor(status),
              ),
            ),
          ),
          _action(b),
        ],
      ),
    );
  }

  Widget _card(Map<String, dynamic> b) {
    final status = _status(b);
    final price = BusinessFinanceParties.number(b['price']);
    final share = BusinessFinanceParties.platformShare(b);
    return Container(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: BusinessBrand.border)),
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 12, 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${b['title'] ?? 'ملزمة'}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: BusinessBrand.ink,
                  ),
                ),
                if (_subtitle(b).isNotEmpty)
                  Text(
                    _subtitle(b),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: BusinessBrand.muted,
                    ),
                  ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    AdminUi.pill(
                      BusinessFinanceParties.bookletStatusLabel(status),
                      _statusColor(status),
                    ),
                    Text(
                      '${BusinessFormat.money(price)} · حصتك ${BusinessFormat.money(share)} · '
                      'مباع ${BusinessFormat.grouped(_sold(b))}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: BusinessBrand.ink,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _action(b),
        ],
      ),
    );
  }

  Widget _sidePanels() {
    final low = widget.lowStock;
    final products = widget.products.where((p) => p['deleted_at'] == null);
    final publishedProducts =
        products.where((p) => '${p['status']}' == 'published').length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminUi.panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AdminUi.panelTitle(
                'قرّب يخلص',
                hint: 'منتجات وصلت حد التنبيه',
                trailing: low.isEmpty
                    ? null
                    : TextButton(
                        onPressed: widget.onManageProducts,
                        child: const Text('عدّل المخزون'),
                      ),
              ),
              if (low.isEmpty) AdminUi.empty('المخزون كله زين'),
              for (final p in low.take(8))
                Container(
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: BusinessBrand.border)),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${p['name'] ?? p['title'] ?? 'منتج'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: BusinessBrand.ink),
                        ),
                      ),
                      const SizedBox(width: 8),
                      AdminUi.pill(
                        BusinessFinanceParties.number(p['stock']) <= 0
                            ? 'خلص'
                            : 'باقي ${BusinessFormat.grouped(p['stock'])}',
                        BusinessFinanceParties.number(p['stock']) <= 0
                            ? BusinessBrand.danger
                            : AdminUi.amber,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AdminUi.panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AdminUi.panelTitle(
                'إدارة المتجر',
                hint:
                    '${BusinessFormat.grouped(publishedProducts)} منتج منشور من ${BusinessFormat.grouped(products.length)}',
              ),
              _link(Icons.inventory_2_outlined, 'المنتجات والمخزون',
                  widget.onManageProducts),
              _link(Icons.category_outlined, 'الأقسام',
                  widget.onManageCategories),
              _link(Icons.view_carousel_outlined, 'البنرات والعروض',
                  widget.onManageBanners),
              _link(Icons.menu_book_outlined, 'الملازم والفلاتر',
                  widget.onManageBooklets),
            ],
          ),
        ),
      ],
    );
  }

  Widget _link(IconData icon, String label, VoidCallback onTap) => InkWell(
    onTap: onTap,
    child: Container(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: BusinessBrand.border)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Icon(icon, size: 20, color: BusinessBrand.muted),
          const SizedBox(width: 10),
          Expanded(child: Text(label)),
          const Icon(Icons.chevron_left_rounded, color: BusinessBrand.muted),
        ],
      ),
    ),
  );
}
