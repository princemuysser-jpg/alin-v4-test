import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/business_format.dart';
import 'business_brand.dart';

/// One party in a sale split: the platform, the teacher, the library, a printer…
/// Its share is stored as a percent; the amount box is a second way to type it.
class SplitParty {
  final String label;
  final TextEditingController percent;
  final IconData icon;
  const SplitParty(this.label, this.percent, this.icon);
}

/// Amount in dinars that a percent of [price] gives.
int splitAmount(num price, num percent) =>
    price <= 0 ? 0 : (price * percent / 100).round();

/// Percent of [price] that an amount in dinars is, to two decimals.
num splitPercentFromAmount(num price, num amount) {
  if (price <= 0) return 0;
  return (amount * 10000 / price).round() / 100;
}

/// Text for a percent without trailing zeros: 20, 33.33, 12.5.
String splitPercentText(num value) {
  final fixed = value.toStringAsFixed(2);
  return fixed.replaceFirst(RegExp(r'\.?0+$'), '');
}

/// Final percents to save, summing to exactly 100, or null if they are wrong.
/// A rounding gap of up to 0.05% (from typing amounts) goes to the first
/// party, which is always the platform.
List<num>? normalizeSplit(List<num?> values) {
  if (values.isEmpty || values.any((v) => v == null || v < 0 || v > 100)) return null;
  final cents = values.map((v) => (v! * 100).round()).toList();
  final gap = 10000 - cents.fold<int>(0, (a, b) => a + b);
  if (gap.abs() > 5) return null;
  cents[0] += gap;
  if (cents[0] < 0 || cents[0] > 10000) return null;
  return cents.map((c) => c / 100).toList();
}

/// «تقسيم المبلغ»: each party's share as a percent and as dinars, kept in step
/// with the sale price, with the total and what is left shown underneath.
class RevenueSplitEditor extends StatefulWidget {
  final TextEditingController price;
  final List<SplitParty> parties;
  final bool locked;
  final String? lockedNote;
  const RevenueSplitEditor({
    super.key,
    required this.price,
    required this.parties,
    this.locked = false,
    this.lockedNote,
  });

  @override
  State<RevenueSplitEditor> createState() => _RevenueSplitEditorState();
}

class _RevenueSplitEditorState extends State<RevenueSplitEditor> {
  late List<TextEditingController> amounts;
  int? typingAmount;

  num get price => num.tryParse(widget.price.text.trim()) ?? 0;
  num percentOf(int i) => num.tryParse(widget.parties[i].percent.text.trim()) ?? 0;

  @override
  void initState() {
    super.initState();
    amounts = [
      for (var i = 0; i < widget.parties.length; i++)
        TextEditingController(text: '${splitAmount(price, percentOf(i))}'),
    ];
    widget.price.addListener(_changed);
    for (final p in widget.parties) {
      p.percent.addListener(_changed);
    }
  }

  @override
  void dispose() {
    widget.price.removeListener(_changed);
    for (final p in widget.parties) {
      p.percent.removeListener(_changed);
    }
    for (final a in amounts) {
      a.dispose();
    }
    super.dispose();
  }

  void _changed() {
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _sync());
    } else {
      _sync();
    }
  }

  void _sync() {
    if (!mounted) return;
    for (var i = 0; i < amounts.length; i++) {
      if (i == typingAmount) continue;
      final text = '${splitAmount(price, percentOf(i))}';
      if (amounts[i].text != text) amounts[i].text = text;
    }
    setState(() {});
  }

  void _amountTyped(int i, String value) {
    final amount = num.tryParse(value.trim());
    if (amount == null) return;
    typingAmount = i;
    widget.parties[i].percent.text = splitPercentText(splitPercentFromAmount(price, amount));
    typingAmount = null;
  }

  void _restToPlatform() {
    num others = 0;
    for (var i = 1; i < widget.parties.length; i++) {
      others += percentOf(i);
    }
    final rest = 100 - others;
    if (rest < 0) return;
    widget.parties.first.percent.text = splitPercentText(rest);
  }

  @override
  Widget build(BuildContext context) {
    num total = 0;
    for (var i = 0; i < widget.parties.length; i++) {
      total += percentOf(i);
    }
    final rest = 100 - total;
    final ok = normalizeSplit([for (var i = 0; i < widget.parties.length; i++) percentOf(i)]) != null;
    final color = ok ? const Color(0xFF178A4C) : const Color(0xFFC62828);
    final restAmount = splitAmount(price, rest.abs());

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: BusinessBrand.softBlue,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('تقسيم المبلغ', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
          const SizedBox(height: 2),
          Text(
            widget.locked
                ? (widget.lockedNote ?? 'المبلغ كله للمنصة.')
                : 'اكتب النسبة أو المبلغ بالدينار، والثاني ينحسب وحده حسب السعر.',
            style: const TextStyle(color: BusinessBrand.muted, fontSize: 11.5),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < widget.parties.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                Icon(widget.parties[i].icon, size: 20, color: BusinessBrand.navy),
                const SizedBox(width: 6),
                Expanded(
                  flex: 3,
                  child: Text(widget.parties[i].label,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                      overflow: TextOverflow.ellipsis),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: widget.parties[i].percent,
                    readOnly: widget.locked,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(isDense: true, labelText: 'النسبة', suffixText: '%'),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 4,
                  child: TextField(
                    controller: amounts[i],
                    readOnly: widget.locked,
                    keyboardType: TextInputType.number,
                    onChanged: (v) => _amountTyped(i, v),
                    decoration: const InputDecoration(isDense: true, labelText: 'المبلغ', suffixText: 'د.ع'),
                  ),
                ),
              ]),
            ),
          Row(children: [
            Icon(ok ? Icons.check_circle_rounded : Icons.error_rounded, color: color, size: 18),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                ok
                    ? 'المجموع 100% — ${BusinessFormat.money(splitAmount(price, 100))}'
                    : rest > 0
                        ? 'باقي ${splitPercentText(rest)}% (${BusinessFormat.money(restAmount)}) ما موزّع'
                        : 'زايد ${splitPercentText(-rest)}% (${BusinessFormat.money(restAmount)}) عن السعر',
                style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 12.5),
              ),
            ),
            if (!ok && !widget.locked && rest > 0 && widget.parties.length > 1)
              TextButton(onPressed: _restToPlatform, child: const Text('الباقي للمنصة')),
          ]),
        ],
      ),
    );
  }
}
