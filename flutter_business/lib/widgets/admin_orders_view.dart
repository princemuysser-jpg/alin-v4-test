import 'package:flutter/material.dart';

import '../core/business_format.dart';
import '../core/business_order_flow.dart';
import '../core/business_order_list.dart';
import 'business_brand.dart';
import 'order_status_chip.dart';

/// Orders list: one row per customer order, one button for its next step.
class AdminOrdersView extends StatelessWidget {
  final List<Map<String, dynamic>> orders;
  final int openCount;
  final int Function(String filter) countFor;
  final String filter;
  final String dateFilter;
  final String sort;
  final String cancelReason;
  final List<String> cancelReasons;
  final TextEditingController searchController;
  final String? selectedKey;
  final bool busy;
  final String Function(String status) statusLabel;
  final String Function(Map<String, dynamic> order) placeOf;
  final ValueChanged<String> onFilter;
  final ValueChanged<String> onSearch;
  final ValueChanged<String> onDate;
  final ValueChanged<String> onSort;
  final ValueChanged<String> onCancelReason;
  final VoidCallback onReceipts;
  final VoidCallback onClear;

  /// Wide screens select the order beside the list; phones open it.
  final void Function(Map<String, dynamic> order, {required bool wide}) onSelect;
  final void Function(Map<String, dynamic> order, OrderNextStep step) onStep;
  final Widget Function(Map<String, dynamic> order) panelBuilder;

  const AdminOrdersView({
    super.key,
    required this.orders,
    required this.openCount,
    required this.countFor,
    required this.filter,
    required this.dateFilter,
    required this.sort,
    required this.cancelReason,
    required this.cancelReasons,
    required this.searchController,
    required this.selectedKey,
    required this.busy,
    required this.statusLabel,
    required this.placeOf,
    required this.onFilter,
    required this.onSearch,
    required this.onDate,
    required this.onSort,
    required this.onCancelReason,
    required this.onReceipts,
    required this.onClear,
    required this.onSelect,
    required this.onStep,
    required this.panelBuilder,
  });

  static const _filters = [
    ('active', 'المفتوحة'), ('new', 'جديد'), ('preparing', 'تجهيز'),
    ('ready', 'جاهز'), ('delivering', 'بالطريق'), ('rejected', 'مرفوضة'),
    ('done', 'مكتملة'), ('cancelled', 'ملغية'), ('all', 'الكل'),
  ];
  static const _dates = {
    'all': 'كل التواريخ', 'today': 'اليوم',
    'week': 'آخر 7 أيام', 'month': 'هذا الشهر',
  };
  static const _sorts = {
    'newest': 'الأحدث أولاً', 'oldest': 'الأقدم أولاً',
    'highest': 'الأعلى مبلغاً',
  };

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) =>
        constraints.maxWidth >= 1040 && constraints.maxHeight >= 520
        ? _wide()
        : _narrow(constraints.maxWidth),
  );

  Widget _narrow(double width) => ListView.builder(
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    padding: EdgeInsets.fromLTRB(
      width >= 700 ? 22 : 14, 16, width >= 700 ? 22 : 14, 28),
    itemCount: orders.isEmpty ? 2 : orders.length + 1,
    itemBuilder: (context, index) {
      if (index == 0) return _header(stacked: width < 700);
      if (orders.isEmpty) return _empty();
      return Padding(
        padding: const EdgeInsets.only(bottom: 11),
        child: _card(orders[index - 1]),
      );
    },
  );

  Widget _wide() {
    final selected = orders.isEmpty
        ? null
        : orders.firstWhere(
            (order) => '${order['_checkout_key']}' == selectedKey,
            orElse: () => orders.first,
          );
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 18, 28, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(stacked: false),
          Expanded(
            child: orders.isEmpty
                ? ListView(children: [_empty()])
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 24),
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: _surface(
                              ListView.separated(
                                shrinkWrap: true,
                                itemCount: orders.length + 1,
                                separatorBuilder: (_, _) => const Divider(
                                  height: 1,
                                  color: BusinessBrand.border,
                                ),
                                itemBuilder: (_, index) => index == 0
                                    ? _tableHead()
                                    : _tableRow(
                                        orders[index - 1],
                                        identical(orders[index - 1], selected),
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 20),
                      SizedBox(
                        width: 350,
                        child: ListView(
                          key: ValueKey('panel-${selected!['_checkout_key']}'),
                          primary: false,
                          padding: const EdgeInsets.only(bottom: 28),
                          children: [
                            _surface(
                              Padding(
                                padding: const EdgeInsets.all(18),
                                child: panelBuilder(selected),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _surface(Widget child) => Material(
    color: BusinessBrand.runtimeCard,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: const BorderSide(color: BusinessBrand.border),
    ),
    clipBehavior: Clip.antiAlias,
    child: child,
  );

  bool get _filtered =>
      searchController.text.trim().isNotEmpty ||
      dateFilter != 'all' ||
      sort != 'newest' ||
      cancelReason != 'all';

  Widget _header({required bool stacked}) {
    final search = TextField(
      controller: searchController,
      onChanged: onSearch,
      textInputAction: TextInputAction.search,
      decoration: const InputDecoration(
        hintText: 'رقم الطلب، الطالب، الهاتف أو المنطقة',
        prefixIcon: Icon(Icons.search_rounded),
      ),
    );
    final controls = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _menu(Icons.date_range_outlined, _dates, dateFilter, onDate),
        _menu(Icons.sort_rounded, _sorts, sort, onSort),
        if (filter == 'cancelled' && cancelReasons.isNotEmpty)
          _menu(
            Icons.report_gmailerrorred_rounded,
            {
              'all': 'كل الأسباب',
              '__without_reason__': 'بدون سبب مسجل',
              for (final reason in cancelReasons) reason: reason,
            },
            cancelReason,
            onCancelReason,
          ),
        if (_filtered)
          TextButton(onPressed: onClear, child: const Text('مسح الفلاتر')),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'الطلبات',
                      style: TextStyle(
                        fontSize: 24,
                        height: 1.3,
                        fontWeight: FontWeight.w800,
                        color: BusinessBrand.ink,
                      ),
                    ),
                    Text(
                      openCount == 0 ? 'ماكو طلبات مفتوحة' : '$openCount مفتوحة',
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: BusinessBrand.muted,
                      ),
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: onReceipts,
                icon: const Icon(Icons.receipt_outlined, size: 19),
                label: const Text('الوصولات'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (stacked) ...[
            search,
            const SizedBox(height: 10),
            controls,
          ] else
            Row(
              children: [
                Expanded(child: search),
                const SizedBox(width: 12),
                controls,
              ],
            ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (value, label) in _filters)
                  if (value != 'rejected' ||
                      filter == value ||
                      countFor(value) > 0)
                    _filterButton(value, label),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterButton(String value, String label) {
    final selected = filter == value;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 7),
      child: Semantics(
        selected: selected,
        button: true,
        child: Material(
          color: selected ? BusinessBrand.runtimePrimary : BusinessBrand.runtimeCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(
              color: selected ? BusinessBrand.runtimePrimary : BusinessBrand.border,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onFilter(value),
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(horizontal: 13),
              alignment: Alignment.center,
              child: Text(
                '$label ${countFor(value)}',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : BusinessBrand.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _menu(
    IconData icon,
    Map<String, String> choices,
    String value,
    ValueChanged<String> onChanged,
  ) => PopupMenuButton<String>(
    tooltip: choices[value] ?? value,
    initialValue: value,
    onSelected: onChanged,
    itemBuilder: (_) => [
      for (final entry in choices.entries)
        PopupMenuItem(value: entry.key, child: Text(entry.value)),
    ],
    child: Container(
      constraints: const BoxConstraints(minHeight: 44, maxWidth: 230),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: BusinessBrand.runtimeCard,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: BusinessBrand.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 19, color: BusinessBrand.muted),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              choices[value] ?? value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, color: BusinessBrand.ink),
            ),
          ),
          const Icon(Icons.expand_more_rounded, size: 20, color: BusinessBrand.muted),
        ],
      ),
    ),
  );

  Widget _empty() => _surface(
    const Padding(
      padding: EdgeInsets.symmetric(horizontal: 20, vertical: 44),
      child: Text(
        'ماكو طلبات هنا',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 15, color: BusinessBrand.muted),
      ),
    ),
  );

  static const _strong = TextStyle(
    fontSize: 15, fontWeight: FontWeight.w700, color: BusinessBrand.ink);
  static const _soft = TextStyle(fontSize: 13, color: BusinessBrand.muted);

  Widget _one(String value, TextStyle style) =>
      Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: style);

  String _name(Map<String, dynamic> order) {
    final name = '${order['student_name'] ?? ''}'.trim();
    return name.isEmpty ? 'طالب غير محدد' : name;
  }

  String _titles(Map<String, dynamic> order) {
    final items = BusinessOrderList.items(order);
    final first = '${items.first['title'] ?? 'طلب'}';
    final qty = BusinessFormat.number(items.first['qty']).round();
    final head = qty > 1 ? '$first × $qty' : first;
    return items.length == 1 ? head : '$head، و${items.length - 1} غيرها';
  }

  Widget _chip(Map<String, dynamic> order) {
    final status = BusinessOrderFlow.leadStatus(order);
    return OrderStatusChip(status: status, label: statusLabel(status));
  }

  Widget _stepButton(Map<String, dynamic> order, {double? width}) {
    final step = BusinessOrderFlow.next(order);
    if (step == null) return SizedBox(width: width);
    final onPressed = busy ? null : () => onStep(order, step);
    final style = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size(width ?? 124, 44)),
      padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 10)),
    );
    final label = Text(step.label, maxLines: 1, softWrap: false);
    return SizedBox(
      width: width,
      child: step.needsManager
          ? FilledButton(onPressed: onPressed, style: style, child: label)
          : OutlinedButton(onPressed: onPressed, style: style, child: label),
    );
  }

  Widget _card(Map<String, dynamic> order) {
    final reason = BusinessOrderList.cancellationReason(order);
    final closed = BusinessOrderList.isClosed(order);
    return _surface(
      InkWell(
        onTap: () => onSelect(order, wide: false),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _one(_name(order), _strong),
                        _one(placeOf(order), _soft),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  _chip(order),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                _titles(order),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14, color: BusinessBrand.ink),
              ),
              if (closed && reason.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Text(
                    'السبب: $reason',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      color: BusinessBrand.danger,
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        BusinessFormat.money(order['total']),
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: BusinessBrand.ink,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  _stepButton(order),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static const _stepWidth = 132.0;

  Widget _tableLine(List<Widget> cells) => Row(
    children: [
      Expanded(flex: 5, child: cells[0]),
      const SizedBox(width: 12),
      Expanded(flex: 6, child: cells[1]),
      const SizedBox(width: 12),
      Expanded(flex: 4, child: cells[2]),
      const SizedBox(width: 12),
      Expanded(flex: 4, child: cells[3]),
      const SizedBox(width: 12),
      SizedBox(width: _stepWidth, child: cells[4]),
    ],
  );

  Widget _tableHead() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
    child: _tableLine([
      for (final label in const [
        'الطالب والوجهة', 'المواد', 'المبلغ', 'المرحلة', 'الخطوة الجاية',
      ])
        _one(
          label,
          const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: BusinessBrand.muted,
          ),
        ),
    ]),
  );

  Widget _tableRow(Map<String, dynamic> order, bool selected) => Material(
    color: selected ? const Color(0xFFEEF4FB) : Colors.transparent,
    child: InkWell(
      onTap: () => onSelect(order, wide: true),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        child: _tableLine([
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _one(_name(order), _strong),
              _one(placeOf(order), _soft),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _one(
                _titles(order),
                const TextStyle(fontSize: 14, color: BusinessBrand.ink),
              ),
              _one('${order['order_number'] ?? ''}', _soft),
            ],
          ),
          _one(BusinessFormat.money(order['total']), _strong),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: _chip(order),
          ),
          _stepButton(order, width: _stepWidth),
        ]),
      ),
    ),
  );
}
