import 'package:flutter/material.dart';

import '../core/business_finance_parties.dart';
import '../core/business_format.dart';
import 'admin_ui.dart';
import 'business_brand.dart';

/// Manager finance: what you earned, who must hand you money, whom you must
/// pay, and the latest receipts. Every figure comes from the finance service.
class AdminFinanceView extends StatefulWidget {
  /// Null when the finance service did not answer.
  final Map<String, dynamic>? overview;
  final List<FinanceBalance> toYou;
  final List<FinanceBalance> byYou;
  final List<Map<String, dynamic>> suppliers;
  final bool balancesLoading;

  /// Parties whose balance could not be loaded.
  final int balancesMissing;
  final List<Map<String, dynamic>> receipts;
  final String Function(Map<String, dynamic> receipt) receiptParty;
  final String? busyKey;
  final ValueChanged<FinanceBalance> onSettle;
  final ValueChanged<Map<String, dynamic>> onSettleSupplier;
  final ValueChanged<FinanceParty> onOpenStatement;
  final VoidCallback onOpenReceipts;
  final VoidCallback onOpenDetails;
  final VoidCallback onRetryBalances;

  const AdminFinanceView({
    super.key,
    required this.overview,
    required this.toYou,
    required this.byYou,
    required this.suppliers,
    required this.balancesLoading,
    required this.balancesMissing,
    required this.receipts,
    required this.receiptParty,
    required this.busyKey,
    required this.onSettle,
    required this.onSettleSupplier,
    required this.onOpenStatement,
    required this.onOpenReceipts,
    required this.onOpenDetails,
    required this.onRetryBalances,
  });

  static const shortList = 6;

  @override
  State<AdminFinanceView> createState() => _AdminFinanceViewState();
}

class _AdminFinanceViewState extends State<AdminFinanceView> {
  bool showAllToYou = false;
  bool showAllByYou = false;

  num? _value(String key) {
    final source = widget.overview;
    if (source == null || !source.containsKey(key)) return null;
    return BusinessFinanceParties.number(source[key]);
  }

  num? get _owedByYou {
    final teachers = _value('teacher_remaining');
    if (teachers == null) return null;
    return teachers + (_value('book_supplier_pending') ?? 0);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 900;
      final gap = wide ? 22.0 : 14.0;
      final toYou = _toYouPanel(wide: wide);
      final byYou = _byYouPanel(wide: wide);
      return AdminUi.page(
        wide: wide,
        children: [
          AdminUi.header(
            title: 'المالية',
            subtitle: 'الأرصدة الرسمية، محسوبة من الطلبات المكتملة والسندات',
            wide: wide,
            actions: [
              OutlinedButton.icon(
                onPressed: widget.onOpenDetails,
                icon: const Icon(Icons.account_balance_rounded, size: 18),
                label: const Text('التفاصيل المالية الكاملة'),
              ),
            ],
          ),
          SizedBox(height: gap),
          AdminUi.stats(
            [
              AdminUi.stat(
                label: 'ربحك',
                hint: 'ربح المنصة من الطلبات المكتملة',
                accent: AdminUi.blue,
                value: AdminUi.amount(_value('platform_profit'), size: 24),
              ),
              AdminUi.stat(
                label: 'إلك',
                hint: 'عند المكتبات والمندوبين والمطابع',
                accent: BusinessBrand.teal,
                value: AdminUi.amount(
                  _value('collector_remaining'),
                  size: 24,
                  color: AdminUi.tealText,
                ),
              ),
              AdminUi.stat(
                label: 'عليك',
                hint: 'للمدرسين وتوريد الكتب للمطابع',
                accent: BusinessBrand.danger,
                value: AdminUi.amount(
                  _owedByYou,
                  size: 24,
                  color: AdminUi.redText,
                ),
              ),
            ],
            wide: wide,
          ),
          if (widget.balancesLoading || widget.balancesMissing > 0) ...[
            const SizedBox(height: 12),
            _balanceNotice(),
          ],
          SizedBox(height: gap),
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: toYou),
                SizedBox(width: gap),
                Expanded(child: byYou),
              ],
            )
          else ...[
            toYou,
            SizedBox(height: gap),
            byYou,
          ],
          SizedBox(height: gap),
          _receipts(wide: wide),
        ],
      );
    },
  );

  Widget _balanceNotice() {
    if (widget.balancesLoading) {
      return const Row(
        children: [
          SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'جاري تحميل أرصدة الحسابات…',
              style: TextStyle(color: BusinessBrand.muted),
            ),
          ),
        ],
      );
    }
    return Row(
      children: [
        const Icon(Icons.info_outline_rounded, color: AdminUi.amber, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'تعذر تحميل رصيد ${widget.balancesMissing} حساب، فالقوائم ممكن تكون ناقصة',
            style: const TextStyle(color: BusinessBrand.ink),
          ),
        ),
        TextButton(
          onPressed: widget.onRetryBalances,
          child: const Text('أعد المحاولة'),
        ),
      ],
    );
  }

  Widget _toYouPanel({required bool wide}) {
    final rows = widget.toYou;
    final visible = showAllToYou
        ? rows
        : rows.take(AdminFinanceView.shortList).toList();
    return AdminUi.panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminUi.panelTitle(
            'إلك: منو لازم يسلمك',
            hint: 'فلوس استلموها من الطلاب وبعدهم ما سلموها',
          ),
          if (rows.isEmpty)
            AdminUi.empty(
              widget.balancesLoading ? 'جاري التحميل…' : 'ماكو أحد عليه فلوس',
            )
          else
            for (final row in visible)
              _partyRow(
                row,
                color: AdminUi.tealText,
                action: 'استلمت المبلغ',
                wide: wide,
              ),
          if (rows.length > AdminFinanceView.shortList)
            _moreButton(
              showAllToYou,
              rows.length,
              () => setState(() => showAllToYou = !showAllToYou),
            ),
        ],
      ),
    );
  }

  Widget _byYouPanel({required bool wide}) {
    final rows = widget.byYou;
    final visible = showAllByYou
        ? rows
        : rows.take(AdminFinanceView.shortList).toList();
    final suppliers = widget.suppliers;
    return AdminUi.panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminUi.panelTitle(
            'عليك: منو لازم تدفعله',
            hint: 'حصص المدرسين وتوريد الكتب',
          ),
          if (rows.isEmpty && suppliers.isEmpty)
            AdminUi.empty(
              widget.balancesLoading ? 'جاري التحميل…' : 'ما عليك شي لأحد',
            ),
          for (final row in visible)
            _partyRow(
              row,
              color: AdminUi.redText,
              action: 'سدّد',
              wide: wide,
            ),
          if (rows.length > AdminFinanceView.shortList)
            _moreButton(
              showAllByYou,
              rows.length,
              () => setState(() => showAllByYou = !showAllByYou),
            ),
          for (final supplier in suppliers) _supplierRow(supplier, wide: wide),
        ],
      ),
    );
  }

  Widget _moreButton(bool expanded, int count, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
    child: TextButton(
      onPressed: onTap,
      child: Text(expanded ? 'عرض أقل' : 'عرض الكل ($count)'),
    ),
  );

  Widget _partyRow(
    FinanceBalance row, {
    required Color color,
    required String action,
    required bool wide,
  }) {
    final party = row.party;
    final busy = widget.busyKey == party.key;
    final subtitle = [
      BusinessFinanceParties.roleLabel(party.role),
      if (party.area.isNotEmpty) party.area,
    ].join(' · ');
    final button = busy
        ? const SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : FilledButton.tonal(
            onPressed: widget.busyKey == null ? () => widget.onSettle(row) : null,
            child: Text(action, maxLines: 1, overflow: TextOverflow.ellipsis),
          );
    return InkWell(
      onTap: () => widget.onOpenStatement(party),
      child: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: BusinessBrand.border)),
        ),
        padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 12, 10),
        child: Row(
          children: [
            AdminUi.avatar(party.name, color),
            const SizedBox(width: 10),
            Expanded(
              flex: wide ? 3 : 1,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    party.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: BusinessBrand.ink,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: BusinessBrand.muted,
                    ),
                  ),
                  if (!wide) ...[
                    const SizedBox(height: 2),
                    AdminUi.amount(row.remaining, size: 16, color: color),
                  ],
                ],
              ),
            ),
            if (wide) ...[
              const SizedBox(width: 8),
              SizedBox(
                width: 130,
                child: AdminUi.amount(
                  row.remaining,
                  size: 17,
                  color: color,
                  alignment: AlignmentDirectional.centerEnd,
                ),
              ),
            ],
            const SizedBox(width: 10),
            if (wide) button else Flexible(child: button),
          ],
        ),
      ),
    );
  }

  Widget _supplierRow(Map<String, dynamic> supplier, {required bool wide}) {
    final name = '${supplier['supplier_name'] ?? 'مطبعة'}';
    final pending = BusinessFinanceParties.number(supplier['pending_amount']);
    final key = 'supplier:${supplier['supplier_key']}';
    final busy = widget.busyKey == key;
    final count = BusinessFinanceParties.number(supplier['orders_count']);
    return Container(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: BusinessBrand.border)),
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 12, 10),
      child: Row(
        children: [
          AdminUi.avatar(name, AdminUi.amber),
          const SizedBox(width: 10),
          Expanded(
            flex: wide ? 3 : 1,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: BusinessBrand.ink,
                  ),
                ),
                Text(
                  count > 0
                      ? 'توريد كتب · ${BusinessFormat.grouped(count)} طلب'
                      : 'توريد كتب',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: BusinessBrand.muted,
                  ),
                ),
                if (!wide) ...[
                  const SizedBox(height: 2),
                  AdminUi.amount(pending, size: 16, color: AdminUi.redText),
                ],
              ],
            ),
          ),
          if (wide) ...[
            const SizedBox(width: 8),
            SizedBox(
              width: 130,
              child: AdminUi.amount(
                pending,
                size: 17,
                color: AdminUi.redText,
                alignment: AlignmentDirectional.centerEnd,
              ),
            ),
          ],
          const SizedBox(width: 10),
          Flexible(
            flex: wide ? 0 : 1,
            child: busy
                ? const SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : FilledButton.tonal(
                    onPressed: widget.busyKey == null
                        ? () => widget.onSettleSupplier(supplier)
                        : null,
                    child: const Text(
                      'سدّد',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _receipts({required bool wide}) {
    final rows = widget.receipts.take(8).toList();
    return AdminUi.panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminUi.panelTitle(
            'آخر السندات',
            trailing: TextButton(
              onPressed: widget.onOpenReceipts,
              child: const Text('كل السندات'),
            ),
          ),
          if (rows.isEmpty)
            AdminUi.empty('ماكو سندات بعد', icon: Icons.receipt_long_outlined),
          for (final receipt in rows) _receiptRow(receipt, wide: wide),
        ],
      ),
    );
  }

  Widget _receiptRow(Map<String, dynamic> receipt, {required bool wide}) {
    final kind = BusinessFinanceParties.receiptKind(receipt);
    final status = '${receipt['status']}';
    final color = switch (status) {
      'received' => AdminUi.tealText,
      'paid' => AdminUi.redText,
      _ => BusinessBrand.muted,
    };
    final cancelled = status == 'reversed' || status == 'cancelled';
    final party = widget.receiptParty(receipt);
    final number = '${receipt['receipt_number'] ?? ''}';
    final meta = [
      AdminUi.date(receipt['created_at']),
      if (number.isNotEmpty && number != 'null') number,
    ].join(' · ');
    return Container(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: BusinessBrand.border)),
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 16, 10),
      child: Row(
        children: [
          AdminUi.pill(kind, color == BusinessBrand.muted ? AdminUi.amber : color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  party,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: BusinessBrand.ink,
                  ),
                ),
                Text(
                  meta,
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
          const SizedBox(width: 8),
          SizedBox(
            width: wide ? 140 : 110,
            child: Opacity(
              opacity: cancelled ? .5 : 1,
              child: AdminUi.amount(
                BusinessFinanceParties.number(receipt['amount']),
                size: 16,
                color: color,
                alignment: AlignmentDirectional.centerEnd,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
