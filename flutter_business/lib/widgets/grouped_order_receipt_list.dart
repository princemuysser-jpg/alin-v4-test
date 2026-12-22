import '../core/business_format.dart';

import 'package:flutter/material.dart';

import 'business_brand.dart';
import 'alin_receipt_template.dart';
import 'alin_slip_print.dart';
import 'grouped_order_receipt_card.dart';

class GroupedOrderReceiptListTile extends StatefulWidget {
  final Map<String, dynamic> order;
  final String? courierName;
  final bool courierView;

  const GroupedOrderReceiptListTile({
    super.key,
    required this.order,
    this.courierName,
    this.courierView = false,
  });

  @override
  State<GroupedOrderReceiptListTile> createState() =>
      _GroupedOrderReceiptListTileState();
}

class _GroupedOrderReceiptListTileState
    extends State<GroupedOrderReceiptListTile> {
  bool printing = false;

  num _n(dynamic value) => receiptNumberValue(value);
  String _money(dynamic value) => BusinessFormat.money(value);

  List<Map<String, dynamic>> get _items =>
      (widget.order['_items'] as List?)?.cast<Map<String, dynamic>>() ??
      <Map<String, dynamic>>[widget.order];

  num _rowTotal(Map<String, dynamic> row) =>
      _n(row['total'] ?? row['total_amount'] ?? row['amount']);
  String _dateText() {
    final raw =
        '${widget.order['completed_at'] ?? widget.order['delivered_at'] ?? widget.order['updated_at'] ?? widget.order['created_at'] ?? ''}';
    final parsed = DateTime.tryParse(raw)?.toLocal();
    if (parsed == null) return '—';
    String two(int value) => value.toString().padLeft(2, '0');
    return '${parsed.year}/${two(parsed.month)}/${two(parsed.day)} • ${two(parsed.hour)}:${two(parsed.minute)}';
  }

  num get _total {
    final grouped = _n(widget.order['_group_total']);
    if (grouped > 0) return grouped;
    return _items.fold<num>(0, (sum, row) => sum + _rowTotal(row));
  }

  Future<void> _showReceipt() async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final width = MediaQuery.sizeOf(dialogContext).width;
        return Dialog(
          insetPadding: EdgeInsets.symmetric(
            horizontal: width < 600 ? 12 : 28,
            vertical: 22,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760, maxHeight: 760),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(
                    children: [
                      const AlinBrandMark(size: 38),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'وصل منصة آلين',
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 17,
                                color: BusinessBrand.navy,
                              ),
                            ),
                            Text(
                              'تفاصيل الطلب الكامل',
                              style: TextStyle(
                                color: BusinessBrand.muted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(dialogContext),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(14),
                    child: AlinReceiptTemplate.order(
                      order: widget.order,
                      courierName: widget.courierName,
                      courierView: widget.courierView,
                      viewerRole: widget.courierView ? 'courier' : '',
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: printing ? null : _printReceipt,
                      icon: const Icon(Icons.print_rounded),
                      label: const Text('طباعة الوصل'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _printReceipt() async {
    if (printing) return;
    setState(() => printing = true);
    try {
      await printAlinOrderSlipFor(context, widget.order, courierName: widget.courierName);
    } finally {
      if (mounted) setState(() => printing = false);
    }
  }

  String _receiptNumber() {
    final explicit =
        '${widget.order['receipt_number'] ?? widget.order['voucher_number'] ?? ''}'
            .trim();
    if (explicit.isNotEmpty) return explicit;
    final orderNumber =
        '${widget.order['order_number'] ?? widget.order['id'] ?? ''}'
            .replaceFirst(RegExp(r'^AL-', caseSensitive: false), '');
    return 'RC-$orderNumber';
  }

  Widget _desktopRow() {
    final items = _items;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: _showReceipt,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              SizedBox(
                width: 178,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _receiptNumber(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                        color: BusinessBrand.navy,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${widget.order['order_number'] ?? widget.order['id'] ?? '—'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: BusinessBrand.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 150,
                child: Text(
                  'وصل طلب • ${items.length} مواد',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: BusinessBrand.ink,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  _dateText(),
                  style: const TextStyle(
                    color: BusinessBrand.muted,
                    fontSize: 12,
                  ),
                ),
              ),
              SizedBox(
                width: 118,
                child: Text(
                  _money(_total),
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                    color: BusinessBrand.navy,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: BusinessBrand.softTeal,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: const Text(
                  'مكتمل',
                  style: TextStyle(
                    color: BusinessBrand.teal,
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 250,
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _showReceipt,
                        icon: const Icon(Icons.visibility_outlined, size: 18),
                        label: const Text('معاينة'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: printing ? null : _printReceipt,
                        icon: printing
                            ? const SizedBox(
                                width: 17,
                                height: 17,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.print_rounded, size: 18),
                        label: Text(printing ? 'جاري...' : 'طباعة / PDF'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _mobileCard() {
    final items = _items;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: _showReceipt,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: BusinessBrand.softTeal,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: const Icon(
                      Icons.receipt_long_rounded,
                      color: BusinessBrand.teal,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _receiptNumber(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                            color: BusinessBrand.navy,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${widget.order['order_number'] ?? widget.order['id'] ?? '—'} • ${items.length} مواد',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: BusinessBrand.ink,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${widget.order['student_name'] ?? 'طالب'} • ${_dateText()}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: BusinessBrand.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        _money(_total),
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                          color: BusinessBrand.navy,
                        ),
                      ),
                      if (widget.courierView)
                        Text(
                          'أجرة التوصيل ${_money(widget.order['_courier_fee'])}',
                          style: const TextStyle(
                            color: BusinessBrand.teal,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _showReceipt,
                      icon: const Icon(Icons.visibility_outlined, size: 19),
                      label: const Text('معاينة'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: printing ? null : _printReceipt,
                      icon: printing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.print_rounded, size: 19),
                      label: Text(printing ? 'جاري...' : 'طباعة / PDF'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) =>
          constraints.maxWidth >= 980 ? _desktopRow() : _mobileCard(),
    );
  }
}
