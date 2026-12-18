import 'package:flutter/material.dart';

import '../core/business_finance_parties.dart';
import '../core/business_format.dart';
import 'business_brand.dart';

class SettlementInput {
  final num amount;
  final String method;
  final String note;

  const SettlementInput({
    required this.amount,
    required this.method,
    required this.note,
  });
}

/// Asks how much was received from (or paid to) a party, then confirms.
/// Amounts above the open balance are refused here to catch typing slips;
/// the full finance page still allows them.
Future<SettlementInput?> showSettlementDialog(
  BuildContext context, {
  required String name,
  required MoneyDirection direction,
  required num remaining,
}) => showDialog<SettlementInput>(
  context: context,
  builder: (_) => _SettlementDialog(
    name: name,
    direction: direction,
    remaining: remaining,
  ),
);

class _SettlementDialog extends StatefulWidget {
  final String name;
  final MoneyDirection direction;
  final num remaining;

  const _SettlementDialog({
    required this.name,
    required this.direction,
    required this.remaining,
  });

  @override
  State<_SettlementDialog> createState() => _SettlementDialogState();
}

class _SettlementDialogState extends State<_SettlementDialog> {
  late final TextEditingController amount = TextEditingController(
    text: '${widget.remaining.round()}',
  );
  final TextEditingController note = TextEditingController();
  String method = 'cash';
  String? error;
  bool confirming = false;

  bool get receiving => widget.direction == MoneyDirection.toYou;

  @override
  void dispose() {
    amount.dispose();
    note.dispose();
    super.dispose();
  }

  num? get value =>
      num.tryParse(amount.text.replaceAll(',', '').replaceAll('٬', '').trim());

  void next() {
    final v = value;
    if (v == null || v <= 0) {
      setState(() => error = 'اكتب مبلغ صحيح');
      return;
    }
    if (v > widget.remaining) {
      setState(() => error =
          'المبلغ أكبر من المتبقي (${BusinessFormat.money(widget.remaining)})');
      return;
    }
    setState(() {
      error = null;
      confirming = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final title = receiving ? 'استلام مبلغ' : 'تسديد مبلغ';
    if (confirming) {
      final v = value ?? 0;
      final left = widget.remaining - v;
      return AlertDialog(
        title: Text('تأكيد $title'),
        content: Text(
          receiving
              ? 'راح يتسجل سند استلام ${BusinessFormat.money(v)} من ${widget.name} '
                    '(${method == 'cash' ? 'نقدي' : 'تحويل'}).\n'
                    'يبقى عليه ${BusinessFormat.money(left)}.'
              : 'راح يتسجل سند دفع ${BusinessFormat.money(v)} إلى ${widget.name} '
                    '(${method == 'cash' ? 'نقدي' : 'تحويل'}).\n'
                    'يبقى إله ${BusinessFormat.money(left)}.',
          style: const TextStyle(height: 1.6),
        ),
        actions: [
          TextButton(
            onPressed: () => setState(() => confirming = false),
            child: const Text('رجوع'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              context,
              SettlementInput(amount: v, method: method, note: note.text),
            ),
            child: Text(receiving ? 'ثبّت الاستلام' : 'ثبّت الدفع'),
          ),
        ],
      );
    }
    return AlertDialog(
      title: Text('$title — ${widget.name}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              receiving
                  ? 'عليه إلك ${BusinessFormat.money(widget.remaining)}'
                  : 'إله عليك ${BusinessFormat.money(widget.remaining)}',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: BusinessBrand.ink,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: amount,
              keyboardType: TextInputType.number,
              onChanged: (_) {
                if (error != null) setState(() => error = null);
              },
              decoration: InputDecoration(
                labelText: 'المبلغ',
                suffixText: 'د.ع',
                errorText: error,
                errorMaxLines: 2,
              ),
            ),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'cash', label: Text('نقدي')),
                ButtonSegment(value: 'transfer', label: Text('تحويل')),
              ],
              selected: {method},
              onSelectionChanged: (v) => setState(() => method = v.first),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: note,
              decoration: const InputDecoration(labelText: 'ملاحظة (اختياري)'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        FilledButton(onPressed: next, child: const Text('التالي')),
      ],
    );
  }
}
