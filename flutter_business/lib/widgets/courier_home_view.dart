import 'package:flutter/material.dart';

import '../core/business_format.dart';
import 'admin_ui.dart';
import 'business_brand.dart';
import 'content_identity.dart';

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
  final VoidCallback? onOpenCompleted;
  final VoidCallback? onOpenReceipts;
  final Future<void> Function()? onRefresh;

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
    this.onOpenCompleted,
    this.onOpenReceipts,
    this.onRefresh,
  });

  static String _firstName(String full) {
    final first = full.trim().split(RegExp(r'\s+')).first;
    return first.isEmpty ? full : first;
  }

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
      final work = _work(wide);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ContentHero(
            section: ContentSection.courierHome,
            title: 'هلا ${_firstName(name)}',
            tagline: 'شغلك وأجورك وحالتك بمكان واحد',
            stats: [
              ContentStat('تنتظر قبولك', BusinessFormat.grouped(waiting),
                  onTap: onOpenOrders),
              ContentStat('بالطريق وبيدك', BusinessFormat.grouped(onTheWay),
                  onTap: onOpenOrders),
              ContentStat('سلّمت اليوم', BusinessFormat.grouped(deliveredToday),
                  onTap: onOpenCompleted ?? onOpenOrders),
            ],
            onRefresh: onRefresh,
          ),
          SizedBox(height: gap),
          _availabilityCard(),
          SizedBox(height: gap),
          _money(),
          SizedBox(height: gap),
          _shortcuts(wide),
          SizedBox(height: gap),
          work,
        ],
      );
    },
  );

  Widget _availabilityCard() {
    final current = _availability.firstWhere((a) => a.$1 == availability,
        orElse: () => _availability.first);
    return AdminUi.panel(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 10, height: 10,
                decoration: BoxDecoration(color: current.$3, shape: BoxShape.circle),
              ),
              const SizedBox(width: 7),
              const Text('حالتك:', style: TextStyle(
                fontWeight: FontWeight.w800, color: BusinessBrand.ink)),
              const SizedBox(width: 4),
            ]),
            for (final a in _availability)
              ChoiceChip(
                avatar: Icon(Icons.circle, size: 10, color: a.$3),
                showCheckmark: false,
                label: Text(a.$2),
                selected: availability == a.$1,
                selectedColor: a.$3.withValues(alpha: .16),
                side: BorderSide(color: a.$3.withValues(
                  alpha: availability == a.$1 ? .7 : .2)),
                labelStyle: TextStyle(
                  fontWeight: availability == a.$1 ? FontWeight.w900 : FontWeight.w600,
                  color: BusinessBrand.ink,
                ),
                onSelected: (_) => onAvailability(a.$1),
              ),
          ],
        ),
      ),
    );
  }

  Widget _shortcuts(bool wide) {
    final items = [
      ContentShortcut(section: ContentSection.courierActive, label: 'الطلبات',
        hint: 'الجديدة واللي بالطريق', onTap: onOpenOrders),
      if (onOpenCompleted != null)
        ContentShortcut(section: ContentSection.courierCompleted, label: 'المكتملة',
          hint: 'اللي سلّمتها', onTap: onOpenCompleted!),
      if (onOpenReceipts != null)
        ContentShortcut(section: ContentSection.courierReceipts, label: 'الوصولات',
          hint: 'وصولات التسليم', onTap: onOpenReceipts!),
      ContentShortcut(section: ContentSection.financeSummary, label: 'حساباتي',
        hint: 'الذمة والتسويات', onTap: onOpenAccount),
    ];
    final perRow = wide ? items.length : 2;
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += perRow) {
      final chunk = items.sublist(i, (i + perRow).clamp(0, items.length));
      if (rows.isNotEmpty) rows.add(const SizedBox(height: 10));
      rows.add(Row(children: [
        for (var j = 0; j < perRow; j++) ...[
          if (j > 0) const SizedBox(width: 10),
          Expanded(child: j < chunk.length ? chunk[j] : const SizedBox()),
        ],
      ]));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }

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

  Widget _work(bool wide) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Icon(Icons.bolt_rounded, color: ContentIdentity.of(
            ContentSection.courierActive).accent),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              'شغلك هسه',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: ContentIdentity.of(ContentSection.courierHome).deep,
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
      if (wide && current.length > 1)
        LayoutBuilder(builder: (context, box) {
          final w = (box.maxWidth - 12) / 2;
          return Wrap(spacing: 12, runSpacing: 12, children: [
            for (final card in current) SizedBox(width: w, child: card),
          ]);
        })
      else
        for (final card in current) ...[card, const SizedBox(height: 10)],
    ],
  );
}
