import 'package:flutter/material.dart';

import '../core/business_format.dart';
import '../core/courier_flow.dart';
import '../core/supplier_stops.dart';
import 'admin_ui.dart';
import 'business_brand.dart';
import 'supplier_stop_tile.dart';

/// One delivery for the courier: who, where, how much to collect, and the
/// single next step. Less common actions sit in a menu.
class CourierOrderCard extends StatefulWidget {
  /// A checkout group as built by the courier dashboard.
  final Map<String, dynamic> order;
  final bool busy;
  final bool inArea;
  final bool hasLocation;
  final ValueChanged<CourierStep> onStep;
  final VoidCallback onReject;
  final VoidCallback onCall;
  final VoidCallback onWhatsApp;
  final VoidCallback onMap;
  final VoidCallback onWaze;
  final VoidCallback onNote;
  final VoidCallback onCopyLocation;
  final VoidCallback? onReceipt;

  const CourierOrderCard({
    super.key,
    required this.order,
    required this.busy,
    required this.inArea,
    required this.hasLocation,
    required this.onStep,
    required this.onReject,
    required this.onCall,
    required this.onWhatsApp,
    required this.onMap,
    required this.onWaze,
    required this.onNote,
    required this.onCopyLocation,
    this.onReceipt,
  });

  static num _n(dynamic v) => num.tryParse('${v ?? ''}') ?? 0;

  static String _text(dynamic v) {
    final t = '${v ?? ''}'.trim();
    return t == 'null' ? '' : t;
  }

  @override
  State<CourierOrderCard> createState() => _CourierOrderCardState();
}

class _CourierOrderCardState extends State<CourierOrderCard> {
  bool showItems = false;

  static Color colorOf(String status) => switch (CourierFlow.stage(status)) {
    0 => AdminUi.amber,
    1 => AdminUi.blue,
    2 => AdminUi.blue,
    3 => BusinessBrand.teal,
    _ => BusinessBrand.muted,
  };

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final status = '${order['status'] ?? 'assigned'}';
    final step = CourierFlow.next(status);
    final color = colorOf(status);
    final items = ((order['_items'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final collect = CourierOrderCard._n(order['_group_total'] ?? order['total']);
    final fee = CourierOrderCard._n(order['_courier_fee']);
    final name = CourierOrderCard._text(order['student_name']);
    final phone = CourierOrderCard._text(order['student_phone']);
    final area = CourierOrderCard._text(order['delivery_area']);
    final landmark = CourierOrderCard._text(order['delivery_landmark']);
    final pickup = CourierOrderCard._text(order['pickup_source_label']);
    final note = CourierOrderCard._text(order['delivery_note']);
    final studentNote = CourierOrderCard._text(order['notes']);
    final hasPin = CourierOrderCard._text(order['delivery_latitude']).isNotEmpty ||
        CourierOrderCard._text(order['delivery_location_url']).isNotEmpty;
    final pinAccuracy = CourierOrderCard._n(order['delivery_location_accuracy']);
    final done = CourierFlow.doneStatuses.contains(status);
    final stops = done
        ? const <SupplierStop>[]
        : SupplierStop.of(items.isEmpty ? [order] : items);
    final number = CourierOrderCard._text(order['order_number']);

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
                  flex: 2,
                  child: AdminUi.pill(CourierFlow.label(status), color),
                ),
                if (!widget.inArea && !done) ...[
                  const SizedBox(width: 6),
                  Flexible(
                    flex: 2,
                    child: AdminUi.pill('خارج منطقتك', AdminUi.redText),
                  ),
                ],
                const Spacer(),
                Flexible(
                  flex: 3,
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
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name.isEmpty ? 'طالب' : name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: BusinessBrand.ink,
                        ),
                      ),
                      if (area.isNotEmpty || landmark.isNotEmpty)
                        Text(
                          [area, landmark].where((e) => e.isNotEmpty).join(' · '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: BusinessBrand.ink),
                        ),
                      if (hasPin && pinAccuracy > 0) ...[
                        const SizedBox(height: 4),
                        AdminUi.pill(
                          pinAccuracy <= 150
                              ? 'الموقع دقيق ±${pinAccuracy.round()} م'
                              : 'الموقع تقريبي ±${pinAccuracy >= 1000 ? '${(pinAccuracy / 1000).toStringAsFixed(1)} كم' : '${pinAccuracy.round()} م'} — اعتمد على النقطة الدالة',
                          pinAccuracy <= 150 ? AdminUi.tealText : AdminUi.redText,
                        ),
                      ],
                      if (pickup.isNotEmpty && stops.isEmpty)
                        Text(
                          'تستلمه من: $pickup',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: BusinessBrand.muted,
                          ),
                        ),
                    ],
                  ),
                ),
                if (phone.isNotEmpty && !done) ...[
                  IconButton.filledTonal(
                    tooltip: 'اتصال',
                    onPressed: widget.onCall,
                    icon: const Icon(Icons.call_rounded, size: 20),
                  ),
                  IconButton.filledTonal(
                    tooltip: 'واتساب',
                    onPressed: widget.onWhatsApp,
                    icon: const Icon(Icons.chat_rounded, size: 20),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            for (final stop in stops) SupplierStopTile(stop: stop),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: BusinessBrand.pastel(AdminUi.amber, strength: .08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          done ? 'استلمت من الطالب' : 'تستلم من الطالب',
                          style: const TextStyle(
                            fontSize: 13,
                            color: BusinessBrand.muted,
                          ),
                        ),
                        AdminUi.amount(collect, size: 20),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text(
                          'أجرتك',
                          style: TextStyle(
                            fontSize: 13,
                            color: BusinessBrand.muted,
                          ),
                        ),
                        AdminUi.amount(
                          fee,
                          size: 16,
                          color: AdminUi.tealText,
                          alignment: AlignmentDirectional.centerEnd,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            InkWell(
              onTap: () => setState(() => showItems = !showItems),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        items.length > 1
                            ? '${items.length} مواد'
                            : CourierOrderCard._text(order['title']).isEmpty
                            ? 'مادة وحدة'
                            : CourierOrderCard._text(order['title']),
                        maxLines: showItems ? 3 : 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: BusinessBrand.ink),
                      ),
                    ),
                    Icon(
                      showItems
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      color: BusinessBrand.muted,
                    ),
                  ],
                ),
              ),
            ),
            if (showItems) ...[
              for (final item in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${CourierOrderCard._text(item['title'])} × ${BusinessFormat.grouped(CourierOrderCard._n(item['qty']) <= 0 ? 1 : item['qty'])}',
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                      Text(
                        BusinessFormat.money(item['total']),
                        style: const TextStyle(
                          fontSize: 13,
                          color: BusinessBrand.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              if (studentNote.isNotEmpty)
                Text(
                  'ملاحظة الطالب: $studentNote',
                  style: const TextStyle(fontSize: 13, color: BusinessBrand.ink),
                ),
              const SizedBox(height: 4),
            ],
            if (note.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  'ملاحظتك: $note',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: BusinessBrand.muted),
                ),
              ),
            if (!done) ...[
              _progress(status),
              const SizedBox(height: 10),
            ],
            if (step != null)
              FilledButton(
                onPressed: widget.busy ? null : () => widget.onStep(step),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  backgroundColor: step.finishes ? BusinessBrand.success : null,
                ),
                child: widget.busy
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
            if (!done) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  if (widget.hasLocation)
                    Expanded(
                      child: TextButton.icon(
                        onPressed: widget.onMap,
                        icon: const Icon(Icons.map_outlined, size: 18),
                        label: const Text('الخريطة', maxLines: 1),
                      ),
                    ),
                  if (widget.onReceipt != null)
                    Expanded(
                      child: TextButton.icon(
                        onPressed: widget.onReceipt,
                        icon: const Icon(Icons.receipt_long_rounded, size: 18),
                        label: const Text('الوصل', maxLines: 1),
                      ),
                    ),
                  if (step?.canReject == true)
                    Expanded(
                      child: TextButton.icon(
                        onPressed: widget.busy ? null : widget.onReject,
                        style: TextButton.styleFrom(
                          foregroundColor: BusinessBrand.danger,
                        ),
                        icon: const Icon(Icons.close_rounded, size: 18),
                        label: const Text('رفض', maxLines: 1),
                      ),
                    ),
                  PopupMenuButton<String>(
                    tooltip: 'خيارات أكثر',
                    onSelected: (value) {
                      if (value == 'waze') {
                        widget.onWaze();
                      } else if (value == 'copy') {
                        widget.onCopyLocation();
                      } else {
                        widget.onNote();
                      }
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: 'note',
                        child: Text('ملاحظة للإدارة'),
                      ),
                      if (widget.hasLocation) ...[
                        const PopupMenuItem(
                          value: 'waze',
                          child: Text('فتح بـ Waze'),
                        ),
                        const PopupMenuItem(
                          value: 'copy',
                          child: Text('نسخ موقع الطالب'),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _progress(String status) {
    final current = CourierFlow.stage(status);
    return Row(
      children: [
        for (var i = 0; i < 4; i++) ...[
          Expanded(
            child: Column(
              children: [
                Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: i < current
                        ? colorOf(status)
                        : BusinessBrand.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  CourierFlow.stageLabels[i + 1],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: i < current ? BusinessBrand.ink : BusinessBrand.muted,
                    fontWeight: i == current - 1 ? FontWeight.w800 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          if (i < 3) const SizedBox(width: 4),
        ],
      ],
    );
  }
}
