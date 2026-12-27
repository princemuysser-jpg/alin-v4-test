import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/business_format.dart';
import '../core/business_report.dart';
import 'admin_ui.dart';
import 'content_identity.dart';
import 'business_brand.dart';

/// Manager reports for a chosen period, on the same rules as the home page.
class AdminReportsView extends StatefulWidget {
  final List<Map<String, dynamic>> orders;
  final String Function(String id) nameOf;
  final DateTime now;
  final String initialPeriod;
  final Widget? appUsers;

  const AdminReportsView({
    super.key,
    required this.orders,
    required this.nameOf,
    required this.now,
    this.initialPeriod = 'month',
    this.appUsers,
  });

  @override
  State<AdminReportsView> createState() => _AdminReportsViewState();
}

class _AdminReportsViewState extends State<AdminReportsView> {
  late String period = widget.initialPeriod;

  @override
  Widget build(BuildContext context) {
    final report = BusinessReport.build(
      widget.orders,
      period: period,
      now: widget.now,
      nameOf: widget.nameOf,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        final gap = wide ? 22.0 : 14.0;
        final panels = [
          _rankPanel(
            'الأكثر مبيعاً',
            'نسخ وقطع مسلّمة',
            report.topItems,
            unit: 'قطعة',
          ),
          _rankPanel(
            'المكتبات',
            'طلبات مسلّمة عن طريق كل مكتبة',
            report.topLibraries,
          ),
          _rankPanel(
            'المندوبين',
            'طلبات وصّلها كل مندوب',
            report.topCouriers,
          ),
          _rankPanel(
            'المناطق',
            'وين تروح الطلبات أكثر',
            report.topAreas,
          ),
        ];
        return AdminUi.page(
          wide: wide,
          children: [
            const ContentHero(
              section: ContentSection.reports,
              tagline: 'المبيعات تنحسب من البضاعة المسلّمة، بدون أجور التوصيل',
            ),
            const SizedBox(height: 12),
            _periods(),
            SizedBox(height: gap),
            _stats(report, wide: wide),
            SizedBox(height: gap),
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: _chart(report)),
                  SizedBox(width: gap),
                  Expanded(flex: 2, child: _split(report)),
                ],
              )
            else ...[
              _chart(report),
              SizedBox(height: gap),
              _split(report),
            ],
            SizedBox(height: gap),
            if (widget.appUsers != null) ...[widget.appUsers!, SizedBox(height: gap)],
            if (wide)
              for (var i = 0; i < panels.length; i += 2) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: panels[i]),
                    SizedBox(width: gap),
                    Expanded(child: panels[i + 1]),
                  ],
                ),
                SizedBox(height: gap),
              ]
            else
              for (final panel in panels) ...[panel, SizedBox(height: gap)],
            _rankPanel(
              'أسباب الإلغاء',
              '${BusinessFormat.grouped(report.ordersCancelled)} طلب انلغى بهالفترة',
              report.cancelReasons,
              unit: 'طلب',
              showSales: false,
              color: BusinessBrand.danger,
            ),
          ],
        );
      },
    );
  }

  Widget _periods() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final p in BusinessReport.periods)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 6),
            child: ChoiceChip(
              label: Text(BusinessReport.periodLabel(p)),
              selected: period == p,
              onSelected: (_) => setState(() => period = p),
            ),
          ),
      ],
    ),
  );

  Widget _stats(BusinessReport r, {required bool wide}) {
    final rate = r.deliveryRate;
    final average = r.averageOrder;
    final items = [
      AdminUi.stat(
        label: 'المبيعات',
        hint: BusinessReport.periodLabel(r.period),
        accent: AdminUi.blue,
        value: AdminUi.amount(r.sales, size: 22),
      ),
      AdminUi.stat(
        label: 'ربحك',
        hint: 'من الطلبات المسلّمة',
        accent: BusinessBrand.teal,
        value: AdminUi.amount(r.profit, size: 22, color: AdminUi.tealText),
      ),
      AdminUi.stat(
        label: 'الطلبات',
        hint:
            '${BusinessFormat.grouped(r.ordersDelivered)} تسلّمت · ${BusinessFormat.grouped(r.ordersCancelled)} انلغت',
        accent: AdminUi.amber,
        value: _big(BusinessFormat.grouped(r.ordersPlaced)),
      ),
      AdminUi.stat(
        label: 'نسبة التسليم',
        hint: average == null
            ? 'ماكو طلبات مسلّمة'
            : 'متوسط الطلب ${BusinessFormat.money(average)}',
        accent: BusinessBrand.danger,
        value: _big(rate == null ? '—' : '${(rate * 100).round()}%'),
      ),
    ];
    if (wide) return AdminUi.stats(items, wide: true);
    return Column(
      children: [
        AdminUi.stats(items.sublist(0, 2), wide: false, compact: true),
        const SizedBox(height: 8),
        AdminUi.stats(items.sublist(2), wide: false, compact: true),
      ],
    );
  }

  Widget _big(String text) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: AlignmentDirectional.centerStart,
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w800,
        color: BusinessBrand.ink,
      ),
    ),
  );

  Widget _chart(BusinessReport r) {
    final bars = r.bars;
    final maximum = bars.fold<num>(0, (m, b) => math.max(m, b.value));
    final every = bars.length <= 12 ? 1 : (bars.length / 7).ceil();
    return AdminUi.panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminUi.panelTitle(
            'المبيعات المسلّمة',
            hint: switch (r.period) {
              'all' => 'آخر 12 شهر، بالألف دينار',
              'month' => 'كل يوم من هالشهر، بالألف دينار',
              _ => 'آخر 7 أيام، بالألف دينار',
            },
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
            child: SizedBox(
              height: 190,
              child: maximum <= 0
                  ? const Center(
                      child: Text(
                        'ماكو مبيعات مسلّمة بهالفترة',
                        style: TextStyle(color: BusinessBrand.muted),
                      ),
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (var i = 0; i < bars.length; i++)
                          Expanded(
                            child: _bar(
                              bars[i],
                              maximum,
                              showLabel: i % every == 0 || i == bars.length - 1,
                              showValue: bars.length <= 12,
                            ),
                          ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bar(
    ReportBar bar,
    num maximum, {
    required bool showLabel,
    required bool showValue,
  }) {
    final ratio = maximum <= 0 ? 0.0 : (bar.value / maximum).toDouble();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (showValue && bar.value > 0)
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                BusinessFormat.grouped(bar.value / 1000),
                style: const TextStyle(fontSize: 11, color: BusinessBrand.muted),
              ),
            ),
          const SizedBox(height: 2),
          Flexible(
            child: FractionallySizedBox(
              heightFactor: math.max(ratio, bar.value > 0 ? .03 : .01),
              child: Container(
                decoration: BoxDecoration(
                  color: bar.value > 0
                      ? BusinessBrand.teal
                      : BusinessBrand.border,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(4),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 16,
            child: showLabel
                ? FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      bar.label,
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 11,
                        color: BusinessBrand.muted,
                      ),
                    ),
                  )
                : null,
          ),
        ],
      ),
    );
  }

  Widget _split(BusinessReport r) {
    final total = r.bookletSales + r.productSales;
    final bookletShare = total <= 0 ? 0.0 : (r.bookletSales / total).toDouble();
    Widget line(String label, num value, Color color) => Padding(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 6),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(label)),
          Flexible(
            child: AdminUi.amount(
              value,
              size: 15,
              alignment: AlignmentDirectional.centerEnd,
            ),
          ),
        ],
      ),
    );
    return AdminUi.panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminUi.panelTitle('شنو انباع', hint: 'الملازم مقابل المنتجات'),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 12,
                child: total <= 0
                    ? const ColoredBox(color: BusinessBrand.border)
                    : Row(
                        children: [
                          if (bookletShare > 0)
                            Expanded(
                              flex: math.max(1, (bookletShare * 1000).round()),
                              child: const ColoredBox(color: BusinessBrand.teal),
                            ),
                          if (bookletShare < 1)
                            Expanded(
                              flex: math.max(
                                1,
                                ((1 - bookletShare) * 1000).round(),
                              ),
                              child: const ColoredBox(color: AdminUi.amber),
                            ),
                        ],
                      ),
              ),
            ),
          ),
          line('الملازم', r.bookletSales, BusinessBrand.teal),
          line('المنتجات', r.productSales, AdminUi.amber),
          const Divider(height: 18),
          line('أجور التوصيل (منفصلة)', r.deliveryFees, BusinessBrand.muted),
          const SizedBox(height: 10),
        ],
      ),
    );
  }

  Widget _rankPanel(
    String title,
    String hint,
    List<ReportRank> rows, {
    String unit = 'طلب',
    bool showSales = true,
    Color color = AdminUi.blue,
  }) {
    final top = rows.fold<num>(0, (m, r) => math.max(m, r.count));
    return AdminUi.panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminUi.panelTitle(title, hint: hint),
          if (rows.isEmpty)
            AdminUi.empty('ماكو بيانات بهالفترة', icon: Icons.bar_chart_rounded),
          for (var i = 0; i < rows.length; i++)
            Container(
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: BusinessBrand.border)),
              ),
              padding: const EdgeInsets.fromLTRB(16, 9, 16, 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      SizedBox(
                        width: 22,
                        child: Text(
                          '${i + 1}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: BusinessBrand.muted,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          rows[i].label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: BusinessBrand.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          '${BusinessFormat.grouped(rows[i].count)} $unit',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: BusinessBrand.ink,
                          ),
                        ),
                      ),
                      if (showSales) ...[
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 96,
                          child: AdminUi.amount(
                            rows[i].sales,
                            size: 14,
                            color: BusinessBrand.muted,
                            alignment: AlignmentDirectional.centerEnd,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 5),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 22),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: top <= 0 ? 0 : (rows[i].count / top).toDouble(),
                        minHeight: 5,
                        backgroundColor: BusinessBrand.pastel(color),
                        color: color,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
