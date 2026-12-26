import 'package:flutter/material.dart';

import '../core/business_finance_parties.dart';
import '../core/business_format.dart';
import 'admin_ui.dart';
import 'business_brand.dart';

/// Manager accounts: one list with role, area, balance and status.
class AdminAccountsView extends StatefulWidget {
  final List<Map<String, dynamic>> accounts;

  /// Official balances keyed by [BusinessFinanceParties.keyOf].
  final Map<String, Map<String, dynamic>> balances;
  final bool balancesLoading;
  final VoidCallback onCreate;
  final ValueChanged<Map<String, dynamic>> onEdit;
  final ValueChanged<Map<String, dynamic>> onOpenStatement;

  const AdminAccountsView({
    super.key,
    required this.accounts,
    required this.balances,
    required this.balancesLoading,
    required this.onCreate,
    required this.onEdit,
    required this.onOpenStatement,
  });

  @override
  State<AdminAccountsView> createState() => _AdminAccountsViewState();
}

class _AdminAccountsViewState extends State<AdminAccountsView> {
  String role = 'all';
  String status = 'all';
  String search = '';
  bool showAll = false;
  final TextEditingController searchController = TextEditingController();

  static const pageSize = 40;

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> get live =>
      widget.accounts.where((a) => a['deleted_at'] == null).toList();

  bool _roleMatches(Map<String, dynamic> a) {
    final r = '${a['role']}';
    if (role == 'all') return true;
    if (role == 'courier') return r == 'courier' || r == 'delegate';
    if (role == 'staff') return r == 'admin' || r == 'accountant';
    return r == role;
  }

  bool _statusMatches(Map<String, dynamic> a) {
    final s = '${a['status']}';
    return switch (status) {
      'all' => true,
      'active' => s == 'active',
      'pending' => s == 'pending',
      _ => s != 'active' && s != 'pending',
    };
  }

  List<Map<String, dynamic>> get visible {
    final query = search.trim().toLowerCase();
    final rows = live.where((a) {
      if (!_roleMatches(a) || !_statusMatches(a)) return false;
      if (query.isEmpty) return true;
      return [
        '${a['name'] ?? ''}',
        '${a['username'] ?? ''}',
        '${a['phone'] ?? ''}',
        '${a['area'] ?? ''}',
        BusinessFinanceParties.roleLabel('${a['role']}'),
      ].join(' ').toLowerCase().contains(query);
    }).toList();
    rows.sort((a, b) {
      final pa = '${a['status']}' == 'pending' ? 0 : 1;
      final pb = '${b['status']}' == 'pending' ? 0 : 1;
      if (pa != pb) return pa.compareTo(pb);
      return _balance(b).abs().compareTo(_balance(a).abs());
    });
    return rows;
  }

  num _balance(Map<String, dynamic> a) {
    final summary = widget.balances[BusinessFinanceParties.keyOf(a)];
    return summary == null ? 0 : BusinessFinanceParties.remaining(summary);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 900;
      final gap = wide ? 22.0 : 14.0;
      final all = live;
      final active = all.where((a) => '${a['status']}' == 'active').length;
      final pending = all.where((a) => '${a['status']}' == 'pending').length;
      final inactive = all.length - active - pending;
      final rows = visible;
      final grouped = role == 'all' && search.trim().isEmpty;
      final shown = showAll || grouped ? rows : rows.take(pageSize).toList();
      return AdminUi.page(
        wide: wide,
        children: [
          AdminUi.header(
            title: 'الحسابات',
            subtitle: 'المدرسون والمكتبات والمندوبون والمطابع والإدارة',
            wide: wide,
            actions: [
              FilledButton.icon(
                onPressed: widget.onCreate,
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                label: const Text('إضافة حساب'),
              ),
            ],
          ),
          SizedBox(height: gap),
          AdminUi.stats(
            [
              AdminUi.stat(
                label: 'فعّالة',
                hint: 'من أصل ${BusinessFormat.grouped(all.length)} حساب',
                accent: BusinessBrand.teal,
                value: _count(active),
                onTap: () => setState(() => status = 'active'),
              ),
              AdminUi.stat(
                label: 'تنتظر موافقتك',
                hint: pending == 0 ? 'ماكو طلبات' : 'اضغط حتى تشوفها',
                accent: AdminUi.amber,
                value: _count(pending),
                onTap: () => setState(() => status = 'pending'),
              ),
              AdminUi.stat(
                label: 'متوقفة',
                hint: 'غير فعّالة أو مرفوضة',
                accent: BusinessBrand.danger,
                value: _count(inactive),
                onTap: () => setState(() => status = 'inactive'),
              ),
            ],
            wide: wide,
            compact: true,
          ),
          SizedBox(height: gap),
          AdminUi.panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                  child: TextField(
                    controller: searchController,
                    onChanged: (v) => setState(() {
                      search = v;
                      showAll = false;
                    }),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: 'ابحث بالاسم، اسم الدخول، الهاتف أو المنطقة',
                      prefixIcon: const Icon(Icons.search_rounded),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                _chips(
                  const [
                    ('all', 'الكل'),
                    ('teacher', 'مدرسين'),
                    ('library', 'مكتبات'),
                    ('courier', 'مندوبين'),
                    ('printer', 'مطابع'),
                    ('staff', 'الإدارة'),
                  ],
                  role,
                  (v) => role = v,
                ),
                _chips(
                  const [
                    ('all', 'كل الحالات'),
                    ('active', 'فعّال'),
                    ('pending', 'ينتظر'),
                    ('inactive', 'متوقف'),
                  ],
                  status,
                  (v) => status = v,
                ),
                if (widget.balancesLoading)
                  const LinearProgressIndicator(minHeight: 2),
                if (wide) _tableHeader(),
                if (rows.isEmpty)
                  AdminUi.empty(
                    'ماكو حسابات مطابقة',
                    icon: Icons.manage_accounts_outlined,
                  ),
                if (grouped)
                  for (final group in _groups(shown)) ...[
                    _groupHeader(group.$1, group.$2.length),
                    for (final a in group.$2) wide ? _tableRow(a) : _card(a),
                  ]
                else
                  for (final a in shown) wide ? _tableRow(a) : _card(a),
                if (!grouped && rows.length > pageSize)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: TextButton(
                      onPressed: () => setState(() => showAll = !showAll),
                      child: Text(
                        showAll ? 'عرض أقل' : 'عرض الكل (${rows.length})',
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
    },
  );

  /// Accounts split by kind, in a fixed order, each group keeping the list order.
  List<(String, List<Map<String, dynamic>>)> _groups(
    List<Map<String, dynamic>> rows,
  ) {
    String groupOf(Map<String, dynamic> a) => switch ('${a['role']}') {
      'teacher' => 'المدرسون',
      'library' => 'المكتبات',
      'courier' || 'delegate' => 'المندوبون',
      'printer' => 'المطابع',
      'admin' || 'accountant' => 'الإدارة',
      _ => 'حسابات أخرى',
    };
    const order = ['المدرسون', 'المكتبات', 'المندوبون', 'المطابع', 'الإدارة', 'حسابات أخرى'];
    final map = <String, List<Map<String, dynamic>>>{};
    for (final a in rows) {
      map.putIfAbsent(groupOf(a), () => []).add(a);
    }
    return [
      for (final name in order)
        if (map[name]?.isNotEmpty == true) (name, map[name]!),
    ];
  }

  Widget _groupHeader(String title, int count) => Container(
    color: BusinessBrand.runtimeBackground,
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
    child: Row(
      children: [
        Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 14,
            color: BusinessBrand.ink,
          ),
        ),
        const SizedBox(width: 8),
        AdminUi.pill('$count', AdminUi.blue),
      ],
    ),
  );

  Widget _count(num value) => FittedBox(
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
  );

  Widget _chips(
    List<(String, String)> options,
    String selected,
    void Function(String) apply,
  ) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
    child: Row(
      children: [
        for (final o in options)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 6),
            child: ChoiceChip(
              label: Text(o.$2),
              selected: selected == o.$1,
              onSelected: (_) => setState(() {
                apply(o.$1);
                showAll = false;
              }),
            ),
          ),
      ],
    ),
  );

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
        Expanded(flex: 4, child: Text('الاسم', style: _headStyle)),
        Expanded(flex: 2, child: Text('النوع', style: _headStyle)),
        Expanded(flex: 2, child: Text('المنطقة', style: _headStyle)),
        Expanded(flex: 3, child: Text('الرصيد', style: _headStyle)),
        Expanded(flex: 2, child: Text('الحالة', style: _headStyle)),
        SizedBox(width: 160),
      ],
    ),
  );

  String _roleText(Map<String, dynamic> a) {
    final r = '${a['role']}';
    if (r == 'admin') {
      return '${a['admin_level']}' == 'super_admin' ? 'مدير عام' : 'مشرف';
    }
    return BusinessFinanceParties.roleLabel(r);
  }

  Widget _status(Map<String, dynamic> a) {
    final s = '${a['status']}';
    return switch (s) {
      'active' => AdminUi.pill('فعّال', BusinessBrand.teal),
      'pending' => AdminUi.pill('ينتظر موافقتك', AdminUi.amber),
      'rejected' => AdminUi.pill('مرفوض', BusinessBrand.danger),
      _ => AdminUi.pill('متوقف', BusinessBrand.danger),
    };
  }

  /// "إلك 25,000" / "عليك 10,000" / "مسوّى", or nothing for staff accounts.
  Widget _balanceCell(Map<String, dynamic> a, {double size = 15}) {
    final r = '${a['role']}';
    if (!BusinessFinanceParties.hasBalance(r)) {
      return const Text('—', style: TextStyle(color: BusinessBrand.muted));
    }
    final summary = widget.balances[BusinessFinanceParties.keyOf(a)];
    if (summary == null) {
      return Text(
        widget.balancesLoading ? '…' : 'غير متوفر',
        style: const TextStyle(fontSize: 13, color: BusinessBrand.muted),
      );
    }
    final value = BusinessFinanceParties.remaining(summary);
    if (value <= 0) {
      return const Text(
        'مسوّى',
        style: TextStyle(fontSize: 13, color: BusinessBrand.muted),
      );
    }
    final toYou = BusinessFinanceParties.direction(r) == MoneyDirection.toYou;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          toYou ? 'إلك ' : 'عليك ',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: toYou ? AdminUi.tealText : AdminUi.redText,
          ),
        ),
        Flexible(
          child: AdminUi.amount(
            value,
            size: size,
            color: toYou ? AdminUi.tealText : AdminUi.redText,
          ),
        ),
      ],
    );
  }

  Widget _actions(Map<String, dynamic> a) {
    final hasStatement = BusinessFinanceParties.hasBalance('${a['role']}');
    return SizedBox(
      width: 160,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (hasStatement)
            Flexible(
              child: TextButton(
                onPressed: () => widget.onOpenStatement(a),
                child: const Text('كشف الحساب', maxLines: 1),
              ),
            ),
          IconButton(
            tooltip: 'تعديل الحساب',
            onPressed: () => widget.onEdit(a),
            icon: const Icon(Icons.edit_outlined, size: 20),
          ),
        ],
      ),
    );
  }

  String _name(Map<String, dynamic> a) {
    final name = '${a['name'] ?? ''}'.trim();
    return name.isEmpty || name == 'null' ? 'بدون اسم' : name;
  }

  String _username(Map<String, dynamic> a) {
    final u = '${a['username'] ?? ''}'.trim();
    return u.isEmpty || u == 'null' ? '' : '@$u';
  }

  String _area(Map<String, dynamic> a) {
    final area = '${a['area'] ?? ''}'.trim();
    return area.isEmpty || area == 'null' ? '—' : area;
  }

  Widget _tableRow(Map<String, dynamic> a) => InkWell(
    onTap: () => widget.onEdit(a),
    child: Container(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: BusinessBrand.border)),
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 8, 6),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Row(
              children: [
                AdminUi.avatar(_name(a), AdminUi.blue),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _name(a),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: BusinessBrand.ink,
                        ),
                      ),
                      if (_username(a).isNotEmpty)
                        Text(
                          _username(a),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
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
          Expanded(flex: 2, child: Text(_roleText(a))),
          Expanded(
            flex: 2,
            child: Text(
              _area(a),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Expanded(
            flex: 3,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: _balanceCell(a),
            ),
          ),
          Expanded(
            flex: 2,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: _status(a),
            ),
          ),
          _actions(a),
        ],
      ),
    ),
  );

  Widget _card(Map<String, dynamic> a) => InkWell(
    onTap: () => widget.onEdit(a),
    child: Container(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: BusinessBrand.border)),
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 6, 10),
      child: Row(
        children: [
          AdminUi.avatar(_name(a), AdminUi.blue),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _name(a),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: BusinessBrand.ink,
                  ),
                ),
                Text(
                  [_roleText(a), if (_area(a) != '—') _area(a)].join(' · '),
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
                  children: [_status(a), _balanceCell(a, size: 14)],
                ),
              ],
            ),
          ),
          if (BusinessFinanceParties.hasBalance('${a['role']}'))
            TextButton.icon(
              onPressed: () => widget.onOpenStatement(a),
              icon: const Icon(Icons.receipt_long_outlined, size: 18),
              label: const Text('كشف'),
            ),
        ],
      ),
    ),
  );
}
