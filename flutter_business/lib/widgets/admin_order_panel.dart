import 'package:flutter/material.dart';

import '../core/business_format.dart';
import '../core/business_order_flow.dart';
import '../core/business_order_list.dart';
import '../core/supplier_stops.dart';
import 'business_brand.dart';
import 'order_status_chip.dart';
import 'supplier_stop_tile.dart';

/// Everything the manager needs to move one order forward.
class AdminOrderPanel extends StatelessWidget {
  final Map<String, dynamic> order;
  final String courierName;
  final String libraryName;
  final bool busy;
  final String Function(String status) statusLabel;
  final ValueChanged<OrderNextStep> onStep;
  final VoidCallback onChangeCourier;
  final VoidCallback onChangeStatus;
  final VoidCallback onCancel;
  final VoidCallback onDetails;
  final VoidCallback onCall;
  final VoidCallback onMap;
  final VoidCallback? onPrint;

  const AdminOrderPanel({
    super.key,
    required this.order,
    required this.courierName,
    required this.libraryName,
    required this.busy,
    required this.statusLabel,
    required this.onStep,
    required this.onChangeCourier,
    required this.onChangeStatus,
    required this.onCancel,
    required this.onDetails,
    required this.onCall,
    required this.onMap,
    this.onPrint,
  });

  static String _text(dynamic value) {
    final text = '${value ?? ''}'.trim();
    return text == 'null' ? '' : text;
  }

  @override
  Widget build(BuildContext context) {
    final status = BusinessOrderFlow.leadStatus(order);
    final step = BusinessOrderFlow.next(order);
    final open = !BusinessOrderList.isClosed(order);
    final delivery = BusinessOrderFlow.isDelivery(order);
    final reason = BusinessOrderList.cancellationReason(order);
    final phone = _text(order['student_phone']);
    final hasMap = _text(order['delivery_location_url']).isNotEmpty;
    const gap = SizedBox(height: 16);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _text(order['student_name']).isEmpty
                        ? 'طالب غير محدد'
                        : _text(order['student_name']),
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: BusinessBrand.ink,
                    ),
                  ),
                  Text(
                    _text(order['order_number']),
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
            if (phone.isNotEmpty && RegExp(r'\d').hasMatch(phone))
              IconButton.outlined(
                tooltip: 'اتصل بالطالب',
                onPressed: onCall,
                icon: const Icon(Icons.call_outlined),
              ),
          ],
        ),
        gap,
        if (open || status == 'completed')
          _stages()
        else
          _closedNotice(status, reason),
        gap,
        if (open)
          for (final stop in SupplierStop.of(BusinessOrderList.items(order))) ...[
            SupplierStopTile(stop: stop, forManager: true),
            const SizedBox(height: 8),
          ],
        if (step != null) ...[
          SizedBox(
            height: 50,
            child: step.needsManager
                ? FilledButton(
                    onPressed: busy ? null : () => onStep(step),
                    child: Text(step.label),
                  )
                : OutlinedButton(
                    onPressed: busy ? null : () => onStep(step),
                    child: Text(step.label),
                  ),
          ),
          if (_hint(status, delivery).isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _hint(status, delivery),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: BusinessBrand.muted),
              ),
            ),
          gap,
        ],
        const Divider(height: 1, color: BusinessBrand.border),
        const SizedBox(height: 10),
        _money(),
        const SizedBox(height: 10),
        const Divider(height: 1, color: BusinessBrand.border),
        const SizedBox(height: 10),
        if (delivery) ...[
          _info(
            Icons.place_outlined,
            [_text(order['delivery_area']), _text(order['delivery_landmark'])]
                .where((value) => value.isNotEmpty)
                .join('، '),
            trailing: hasMap
                ? TextButton(onPressed: onMap, child: const Text('الخريطة'))
                : null,
          ),
          _info(
            Icons.delivery_dining_outlined,
            courierName.isEmpty ? 'بعده بدون مندوب' : courierName,
          ),
        ] else
          _info(
            Icons.storefront_outlined,
            libraryName.isEmpty ? 'استلام من مكتبة' : 'استلام من $libraryName',
          ),
        if (phone.isNotEmpty) _info(Icons.call_outlined, phone),
        if (_text(order['notes']).isNotEmpty)
          _info(Icons.sticky_note_2_outlined, _text(order['notes'])),
        if (_text(order['delivery_note']).isNotEmpty)
          _info(Icons.chat_outlined, 'المندوب: ${_text(order['delivery_note'])}'),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (onPrint != null &&
                !BusinessOrderList.allStatus(
                  order,
                  const {'cancelled', 'canceled', 'rejected'},
                ))
              FilledButton.tonalIcon(
                onPressed: onPrint,
                icon: const Icon(Icons.print_rounded, size: 18),
                label: const Text('طباعة الوصل'),
              ),
            OutlinedButton(
              onPressed: onDetails,
              child: const Text('السجل والتفاصيل'),
            ),
            if (BusinessOrderFlow.canChangeCourier(order) &&
                courierName.isNotEmpty &&
                step?.action != OrderAction.assignCourier)
              OutlinedButton(
                onPressed: busy ? null : onChangeCourier,
                child: const Text('غيّر المندوب'),
              ),
            if (open)
              OutlinedButton(
                onPressed: busy ? null : onChangeStatus,
                child: const Text('مرحلة ثانية'),
              ),
            if (open)
              OutlinedButton(
                onPressed: busy ? null : onCancel,
                style: OutlinedButton.styleFrom(
                  foregroundColor: BusinessBrand.danger,
                ),
                child: const Text('إلغاء الطلب'),
              ),
          ],
        ),
      ],
    );
  }

  String _hint(String status, bool delivery) {
    final name = courierName.isEmpty ? 'المندوب' : courierName;
    return switch (status) {
      'assigned' when delivery => 'ينتظر $name يقبل الطلب',
      'accepted' when delivery => '$name قبل الطلب، وراح يستلمه',
      'picked_up' => 'الطلب عند $name',
      'out_for_delivery' => '$name بالطريق للطالب',
      'rejected' => 'الطلب يرجع مفتوح ويروح للمندوب الجديد',
      _ => '',
    };
  }

  Widget _closedNotice(String status, String reason) => Container(
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: BusinessBrand.pastel(BusinessBrand.danger, strength: .09),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OrderStatusChip(status: status, label: statusLabel(status)),
        if (reason.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'السبب: $reason',
            style: const TextStyle(fontSize: 14, color: BusinessBrand.ink),
          ),
        ],
      ],
    ),
  );

  Widget _stages() {
    final labels = BusinessOrderFlow.stages(order);
    final current = BusinessOrderFlow.stageIndex(order);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: Column(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < current
                        ? const Color(0xFF0B736E)
                        : i == current
                        ? const Color(0xFFC9820F)
                        : Colors.transparent,
                    border: Border.all(
                      width: 2,
                      color: i < current
                          ? const Color(0xFF0B736E)
                          : i == current
                          ? const Color(0xFFC9820F)
                          : const Color(0xFFB7C3D0),
                    ),
                  ),
                  child: i < current
                      ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
                      : null,
                ),
                const SizedBox(height: 5),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    labels[i],
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: i <= current ? FontWeight.w700 : FontWeight.w400,
                      color: i <= current ? BusinessBrand.ink : BusinessBrand.muted,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _money() {
    num n(dynamic value) => BusinessFormat.number(value);
    final items = BusinessOrderList.items(order);
    final fee = n(order['delivery_fee']);
    final courierFee = n(order['courier_fee']);
    final done = BusinessOrderFlow.leadStatus(order) == 'completed';
    final profit = items.fold<num>(0, (sum, row) => sum + n(row['platform_profit']));

    Widget line(String label, num value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 14, color: BusinessBrand.muted),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            BusinessFormat.grouped(value),
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: BusinessBrand.ink,
            ),
          ),
        ],
      ),
    );

    return Column(
      children: [
        for (final row in items)
          line(
            n(row['qty']) > 1
                ? '${row['title'] ?? 'مادة'} × ${n(row['qty']).round()}'
                : '${row['title'] ?? 'مادة'}',
            n(row['total']) - n(row['delivery_fee']),
          ),
        if (fee > 0) line('التوصيل', fee),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'يدفع الطالب',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: BusinessBrand.ink,
                  ),
                ),
              ),
              Text(
                BusinessFormat.money(order['total']),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: BusinessBrand.ink,
                ),
              ),
            ],
          ),
        ),
        if (courierFee > 0) line('أجرة المندوب', courierFee),
        if (done) line('ربح المنصة', profit),
      ],
    );
  }

  Widget _info(IconData icon, String text, {Widget? trailing}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Icon(icon, size: 20, color: BusinessBrand.muted),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text.isEmpty ? '—' : text,
            style: const TextStyle(fontSize: 14, color: BusinessBrand.ink),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}
