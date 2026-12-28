import 'package:flutter/material.dart';

import '../core/supplier_closure.dart';

/// Open or closed state of a supplier's shop, with the button to change it.
class SupplierClosureCard extends StatelessWidget {
  final SupplierClosure? closure;
  final bool busy;

  /// Wording for the manager instead of the supplier himself.
  final bool forManager;
  final VoidCallback onClose;
  final VoidCallback onOpen;

  const SupplierClosureCard({
    super.key,
    required this.closure,
    required this.busy,
    required this.onClose,
    required this.onOpen,
    this.forManager = false,
  });

  @override
  Widget build(BuildContext context) {
    final closed = closure != null;
    final color = closed ? const Color(0xFFC43D45) : const Color(0xFF1B7F4B);
    final title = closed
        ? '${forManager ? 'المحل' : 'محلك'} مسدود، يفتح ${SupplierClosure.dayLabel(closure!.reopenOn)}'
        : forManager ? 'المحل مفتوح' : 'محلك مفتوح';
    final note = closed ? closure!.note : '';
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: closed ? const Color(0xFFFDEEEE) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: .3)),
      ),
      child: Row(children: [
        Container(
          width: 46, height: 46,
          decoration: BoxDecoration(
            color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(14)),
          child: Icon(closed ? Icons.lock_clock_rounded : Icons.storefront_rounded, color: color),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5, color: color)),
          const SizedBox(height: 2),
          Text(
            closed
                ? 'المواد مخفية من المتجر وترجع وحدها${note.isEmpty ? '' : ' • $note'}'
                : forManager ? 'المواد تطلع بالمتجر' : 'إذا عطلة أو ظرف، سده حتى ما يجيك طلب',
            style: const TextStyle(fontSize: 13, height: 1.45, color: Color(0xFF475467))),
        ])),
        const SizedBox(width: 10),
        busy
            ? const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.5))
            : closed
            ? FilledButton(
                onPressed: onOpen,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF1B7F4B), foregroundColor: Colors.white),
                child: const Text('افتحه'),
              )
            : OutlinedButton(
                onPressed: onClose,
                style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFC43D45)),
                child: const Text('سد المحل'),
              ),
      ]),
    );
  }
}

/// Asks until when; returns the reopening day and a note, or null.
Future<(DateTime, String)?> askSupplierClosure(
  BuildContext context, {
  int openOrders = 0,
}) async {
  final now = DateTime.now();
  DateTime plus(int days) => DateTime(now.year, now.month, now.day + days);
  final note = TextEditingController();
  var reopen = plus(1);
  var custom = false;
  final result = await showDialog<(DateTime, String)>(
    context: context,
    builder: (dc) => StatefulBuilder(builder: (dc, set) {
      Widget option(String label, String hint, bool selected, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: selected ? const Color(0xFFFDEEEE) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  width: selected ? 1.6 : 1,
                  color: selected ? const Color(0xFFC43D45) : const Color(0xFFD5DCE6)),
              ),
              child: Row(children: [
                Icon(selected ? Icons.check_circle_rounded : Icons.circle_outlined, size: 21,
                  color: selected ? const Color(0xFFC43D45) : const Color(0xFF98A2B3)),
                const SizedBox(width: 10),
                Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800))),
                Text(hint, style: const TextStyle(fontSize: 12.5, color: Color(0xFF475467))),
              ]),
            ),
          ),
        ),
      );
      return AlertDialog(
        title: const Text('لحد يمته مسدود؟'),
        content: SizedBox(width: 420, child: SingleChildScrollView(child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            option('اليوم بس', 'يفتح ${SupplierClosure.dayLabel(plus(1))}',
              !custom && reopen == plus(1), () => set(() { custom = false; reopen = plus(1); })),
            option('اليوم وباچر', 'يفتح ${SupplierClosure.dayLabel(plus(2))}',
              !custom && reopen == plus(2), () => set(() { custom = false; reopen = plus(2); })),
            option('يوم ثاني', custom ? 'يفتح ${SupplierClosure.dayLabel(reopen)}' : 'اختار يوم الفتح',
              custom, () async {
                final day = await showDatePicker(
                  context: dc,
                  helpText: 'أي يوم يفتح المحل؟',
                  initialDate: reopen.isBefore(plus(1)) ? plus(1) : reopen,
                  firstDate: plus(1),
                  lastDate: plus(60),
                );
                if (day != null) set(() { custom = true; reopen = day; });
              }),
            const SizedBox(height: 4),
            TextField(
              controller: note,
              maxLength: 200,
              decoration: const InputDecoration(
                labelText: 'السبب (اختياري)', hintText: 'عطلة، جرد', counterText: ''),
            ),
            const SizedBox(height: 10),
            Text(
              openOrders > 0
                  ? 'المواد تختفي من المتجر وترجع وحدها. وانتبه: بعدك ما مجهّز ${switch (openOrders) { 1 => 'طلب واحد', 2 => 'طلبين', <= 10 => '$openOrders طلبات', _ => '$openOrders طلب' }}. جهّزها قبل ما تسد لو بلّغ الإدارة.'
                  : 'المواد تختفي من المتجر وترجع وحدها بيوم الفتح.',
              style: TextStyle(fontSize: 13, height: 1.5,
                fontWeight: openOrders > 0 ? FontWeight.w700 : FontWeight.w400,
                color: openOrders > 0 ? const Color(0xFF9A6700) : const Color(0xFF475467))),
          ],
        ))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dc), child: const Text('رجوع')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFC43D45), foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(dc, (reopen, note.text.trim())),
            child: const Text('سد المحل'),
          ),
        ],
      );
    }),
  );
  WidgetsBinding.instance.addPostFrameCallback((_) => note.dispose());
  return result;
}
