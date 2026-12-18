import 'package:flutter/material.dart';

import '../core/business_format.dart';
import 'admin_ui.dart';
import 'business_brand.dart';

/// Courier home: availability, money owed to the platform, today's counts,
/// and the deliveries to work on now, each with its next step.
class CourierHomeView extends StatelessWidget {
  final String name;
  final String availability;
  final ValueChanged<String> onAvailability;

  /// Cash the courier still holds for the platform. Null when unknown.
  final num? owed;
  final num earned;
  final int waiting;
  final int onTheWay;
  final int deliveredToday;
  final List<Widget> current;
  final int openCount;
  final VoidCallback onOpenOrders;
  final VoidCallback onOpenAccount;

  const CourierHomeView({
    super.key,
    required this.name,
    required this.availability,
    required this.onAvailability,
    required this.owed,
    required this.earned,
    required this.waiting,
    required this.onTheWay,
    required this.deliveredToday,
    required this.current,
    required this.openCount,
    required this.onOpenOrders,
    required this.onOpenAccount,
  });

  static const _availability = [
    ('available', 'متاح', BusinessBrand.teal),
    ('busy', 'مشغول', AdminUi.amber),
    ('offline', 'خارج الخدمة', BusinessBrand.muted),
  ];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 900;
      final gap = wide ? 18.0 : 12.0;
      final work = _work();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'هلا $name',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: wide ? 26 : 22,
              fontWeight: FontWeight.w800,
              color: BusinessBrand.ink,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final a in _availability)
                ChoiceChip(
                  avatar: Icon(Icons.circle, size: 10, color: a.$3),
                  showCheckmark: false,
                  label: Text(a.$2),
                  selected: availability == a.$1,
                  onSelected: (_) => onAvailability(a.$1),
                ),
            ],
          ),
          SizedBox(height: gap),
          _money(),
          SizedBox(height: gap),
          AdminUi.stats(
            [
              _count('تنتظر قبولك', waiting, AdminUi.amber),
              _count('بالطريق وبيدك', onTheWay, AdminUi.blue),
              _count('سلّمت اليوم', deliveredToday, BusinessBrand.teal),
            ],
            wide: wide,
            compact: true,
          ),
          SizedBox(height: gap),
          work,
        ],
      );
    },
  );

  Widget _money() => AdminUi.panel(
    child: InkWell(
      onTap: onOpenAccount,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'بذمتك للإدارة',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: BusinessBrand.ink,
                    ),
                  ),
                  AdminUi.amount(owed, size: 22, color: AdminUi.redText),
                  const Text(
                    'فلوس استلمتها من الطلاب وبعدك ما سلمتها',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: BusinessBrand.muted),
                  ),
                ],
              ),
            ),
            Container(
              width: 1,
              height: 54,
              margin: const EdgeInsets.symmetric(horizontal: 12),
              color: BusinessBrand.border,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'أجورك',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: BusinessBrand.ink,
                    ),
                  ),
                  AdminUi.amount(earned, size: 22, color: AdminUi.tealText),
                  const Text(
                    'من الطلبات المسلّمة',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: BusinessBrand.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _count(String label, int value, Color color) => AdminUi.stat(
    label: label,
    hint: '',
    accent: color,
    onTap: onOpenOrders,
    value: FittedBox(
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
    ),
  );

  Widget _work() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          const Expanded(
            child: Text(
              'شغلك هسه',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: BusinessBrand.ink,
              ),
            ),
          ),
          if (openCount > current.length)
            Flexible(
              child: TextButton(
                onPressed: onOpenOrders,
                child: Text('كل الطلبات ($openCount)', maxLines: 1),
              ),
            ),
        ],
      ),
      const SizedBox(height: 6),
      if (current.isEmpty)
        AdminUi.panel(
          child: AdminUi.empty(
            'ماكو طلبات عليك هسه. أول ما تتعيّن إلك طلبية تطلع هنا',
            icon: Icons.delivery_dining_outlined,
          ),
        ),
      for (final card in current) ...[card, const SizedBox(height: 10)],
    ],
  );
}
