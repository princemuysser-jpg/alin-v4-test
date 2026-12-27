import 'package:flutter/material.dart';

import '../core/business_format.dart';
import '../core/library_flow.dart';
import '../core/library_tools.dart';
import 'admin_ui.dart';
import 'business_brand.dart';

/// One order at a library: what to prepare, for whom, and the next step.
class LibraryOrderCard extends StatelessWidget {
  final Map<String, dynamic> order;
  final bool busy;
  final String profitLabel;
  final String noteLabel;
  final bool canPreview;
  final ValueChanged<LibraryStep> onStep;
  final VoidCallback onCancel;
  final VoidCallback onNote;
  final VoidCallback onPreview;
  final VoidCallback onCall;

  /// Opens a ready message to the student; shown for ready pickup orders.
  final VoidCallback? onNotify;

  /// Prints the pickup receipt.
  final VoidCallback? onReceipt;

  /// Today, for how long a ready order has waited. Defaults to now.
  final DateTime? now;

  const LibraryOrderCard({
    super.key,
    required this.order,
    required this.busy,
    required this.profitLabel,
    required this.noteLabel,
    required this.canPreview,
    required this.onStep,
    required this.onCancel,
    required this.onNote,
    required this.onPreview,
    required this.onCall,
    this.onNotify,
    this.onReceipt,
    this.now,
  });

  static String _text(dynamic v) {
    final t = '${v ?? ''}'.trim();
    return t == 'null' ? '' : t;
  }

  static num _n(dynamic v) => num.tryParse('${v ?? ''}') ?? 0;

  static Color colorOf(Map<String, dynamic> order) =>
      switch (LibraryFlow.stage(order)) {
        0 => AdminUi.amber,
        1 => AdminUi.blue,
        2 => BusinessBrand.teal,
        3 => BusinessBrand.muted,
        _ => LibraryFlow.isDelivery(order) ? AdminUi.blue : BusinessBrand.danger,
      };

  @override
  Widget build(BuildContext context) {
    final step = LibraryFlow.next(order);
    final color = colorOf(order);
    final delivery = LibraryFlow.isDelivery(order);
    final status = '${order['status']}';
    final done = LibraryFlow.doneStatuses.contains(status);
    final closed = done ||
        const {'cancelled', 'canceled', 'rejected'}.contains(status);
    final number = _text(order['order_number']);
    final title = _text(order['title']);
    final name = _text(order['student_name']);
    final phone = _text(order['student_phone']);
    final qty = _n(order['qty']) <= 0 ? 1 : _n(order['qty']);
    final paid = '${order['payment_status']}' == 'paid';
    final studentNote = _text(order['notes']);
    final ownNote = _text(order['library_note']);
    final reason = _text(order['cancellation_reason']);
    final waited = LibraryTools.waitingDays(order, now ?? DateTime.now());
    final canNotify = onNotify != null && status == 'ready' && !delivery &&
        phone.isNotEmpty;
    final canReceipt = onReceipt != null && !delivery &&
        (status == 'ready' || done);

    final String collectLabel;
    if (delivery) {
      collectLabel = 'يستلم المندوب من الطالب';
    } else if (paid) {
      collectLabel = 'مدفوع';
    } else if (done) {
      collectLabel = 'استلمت من الطالب';
    } else {
      collectLabel = 'تستلم من الطالب';
    }

    return AdminUi.panel(
      child: Container(
        decoration: BoxDecoration(
          border: BorderDirectional(start: BorderSide(color: color, width: 4)),
        ),
        padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Flexible(
                  flex: 3,
                  child: AdminUi.pill(LibraryFlow.label(order), color),
                ),
                if (waited != null && waited >= 2) ...[
                  const SizedBox(width: 6),
                  AdminUi.pill(waited == 2 ? 'من يومين' : 'من $waited أيام', BusinessBrand.danger),
                ],
                const Spacer(),
                Flexible(
                  flex: 2,
                  child: Text(
                    number.isEmpty ? '' : '#$number',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: BusinessBrand.muted,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              qty > 1 ? '$title × ${BusinessFormat.grouped(qty)}' : title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: BusinessBrand.ink,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Text(
                    name.isEmpty ? 'طالب' : name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: BusinessBrand.ink),
                  ),
                ),
                if (phone.isNotEmpty && !closed)
                  IconButton(
                    tooltip: 'اتصال بالطالب',
                    onPressed: onCall,
                    icon: const Icon(Icons.call_outlined, size: 20),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        collectLabel,
                        style: const TextStyle(
                          fontSize: 13,
                          color: BusinessBrand.muted,
                        ),
                      ),
                      AdminUi.amount(_n(order['total']), size: 18),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        profitLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: BusinessBrand.muted,
                        ),
                      ),
                      AdminUi.amount(
                        _n(order['library_profit']),
                        size: 16,
                        color: AdminUi.tealText,
                        alignment: AlignmentDirectional.centerEnd,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (studentNote.isNotEmpty || ownNote.isNotEmpty || reason.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (studentNote.isNotEmpty)
                      Text(
                        'ملاحظة الطالب: $studentNote',
                        style: const TextStyle(fontSize: 13),
                      ),
                    if (ownNote.isNotEmpty)
                      Text(
                        '$noteLabel: $ownNote',
                        style: const TextStyle(
                          fontSize: 13,
                          color: BusinessBrand.muted,
                        ),
                      ),
                    if (reason.isNotEmpty)
                      Text(
                        'سبب الإلغاء: $reason',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AdminUi.redText,
                        ),
                      ),
                  ],
                ),
              ),
            if (step != null) ...[
              const SizedBox(height: 10),
              FilledButton(
                onPressed: busy ? null : () => onStep(step),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                  backgroundColor: step.finishes ? BusinessBrand.success : null,
                ),
                child: busy
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        step.label,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
              ),
            ],
            if (canNotify) ...[
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: busy ? null : onNotify,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF128C4A),
                      side: const BorderSide(color: Color(0xFF7FD3A3)),
                      minimumSize: const Size.fromHeight(42),
                    ),
                    icon: const Icon(Icons.chat_rounded, size: 19),
                    label: const Text('بلّغ الطالب', maxLines: 1),
                  ),
                ),
                if (canReceipt) ...[
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: busy ? null : onReceipt,
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 42)),
                    icon: const Icon(Icons.receipt_long_rounded, size: 18),
                    label: const Text('الوصل', maxLines: 1),
                  ),
                ],
              ]),
            ],
            if (closed && canReceipt) ...[
              const SizedBox(height: 4),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: busy ? null : onReceipt,
                  icon: const Icon(Icons.receipt_long_rounded, size: 18),
                  label: const Text('طباعة الوصل', maxLines: 1),
                ),
              ),
            ],
            if (!closed) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  if (canPreview)
                    Expanded(
                      child: TextButton.icon(
                        onPressed: busy ? null : onPreview,
                        icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                        label: const Text('معاينة وطباعة', maxLines: 1),
                      ),
                    ),
                  if (canReceipt && !canNotify)
                    Expanded(
                      child: TextButton.icon(
                        onPressed: busy ? null : onReceipt,
                        icon: const Icon(Icons.receipt_long_rounded, size: 18),
                        label: const Text('الوصل', maxLines: 1),
                      ),
                    ),
                  Expanded(
                    child: TextButton.icon(
                      onPressed: busy ? null : onNote,
                      icon: const Icon(Icons.sticky_note_2_outlined, size: 18),
                      label: const Text('ملاحظة', maxLines: 1),
                    ),
                  ),
                  if (LibraryFlow.canCancel(order))
                    Expanded(
                      child: TextButton.icon(
                        onPressed: busy ? null : onCancel,
                        style: TextButton.styleFrom(
                          foregroundColor: BusinessBrand.danger,
                        ),
                        icon: const Icon(Icons.close_rounded, size: 18),
                        label: const Text('إلغاء', maxLines: 1),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
