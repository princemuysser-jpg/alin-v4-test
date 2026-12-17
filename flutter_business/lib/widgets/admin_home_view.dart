import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/business_dashboard_insights.dart';
import '../core/business_format.dart';
import '../core/business_order_list.dart';
import 'business_brand.dart';

/// One thing that needs the manager, with a single action.
class AdminHomeTask {
  final IconData icon;
  final Color accent;
  final String title;
  final String detail;
  final String action;
  final VoidCallback onTap;

  const AdminHomeTask({
    required this.icon,
    required this.accent,
    required this.title,
    required this.detail,
    required this.action,
    required this.onTap,
  });
}

/// Manager home: what needs attention, money, open orders, then activity.
class AdminHomeView extends StatelessWidget {
  final List<AdminHomeTask> tasks;
  final List<Map<String, dynamic>> groupedOrders;
  final num weekProfit;
  final List<num> salesByDay;
  final num? totalSales;

  /// Null when the finance service did not answer: never shown as zero.
  final num? owedToPlatform;
  final num? owedByPlatform;
  final ValueChanged<String> onOpenOrders;
  final ValueChanged<Map<String, dynamic>> onOpenOrder;
  final VoidCallback onOpenFinance;
  final String Function(String status) statusLabel;
  final DateTime now;

  const AdminHomeView({
    super.key,
    required this.tasks,
    required this.groupedOrders,
    required this.weekProfit,
    required this.salesByDay,
    required this.totalSales,
    required this.owedToPlatform,
    required this.owedByPlatform,
    required this.onOpenOrders,
    required this.onOpenOrder,
    required this.onOpenFinance,
    required this.statusLabel,
    required this.now,
  });

  static const _tealText = Color(0xFF0B625E);
  static const _redText = Color(0xFF9E2731);
  static const _blue = Color(0xFF3F78C9);
  static const _amber = Color(0xFFC9820F);

  static String headline(int count) => switch (count) {
    0 => 'كل شي ماشي، ماكو شي ينتظرك',
    1 => 'عندك شغلة وحدة تنتظرك',
    2 => 'عندك شغلتين تنتظرك',
    _ => 'عندك $count شغلات تنتظرك',
  };

  static const _months = [
    'كانون الثاني', 'شباط', 'آذار', 'نيسان', 'أيار', 'حزيران', 'تموز', 'آب',
    'أيلول', 'تشرين الأول', 'تشرين الثاني', 'كانون الأول',
  ];
  static const _days = [
    'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد',
  ];

  static String dateLabel(DateTime date) =>
      '${_days[date.weekday - 1]}، ${date.day} ${_months[date.month - 1]}';

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 900;
      final gap = wide ? 22.0 : 14.0;
      return ListView(
        padding: EdgeInsets.fromLTRB(wide ? 28 : 14, 18, wide ? 28 : 14, 32),
        children: [
          Text(
            dateLabel(now),
            style: const TextStyle(fontSize: 14, color: BusinessBrand.muted),
          ),
          const SizedBox(height: 2),
          Text(
            headline(tasks.length),
            style: TextStyle(
              fontSize: wide ? 28 : 23,
              height: 1.35,
              fontWeight: FontWeight.w800,
              color: BusinessBrand.ink,
            ),
          ),
          SizedBox(height: gap),
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (tasks.isNotEmpty) ...[
                  Expanded(flex: 5, child: _taskList(compact: false)),
                  SizedBox(width: gap),
                ],
                Expanded(flex: 3, child: _money(wide: true)),
              ],
            )
          else ...[
            if (tasks.isNotEmpty) ...[
              _taskList(compact: true),
              SizedBox(height: gap),
            ],
            _money(wide: false),
          ],
          SizedBox(height: gap),
          _stages(wide: wide),
          SizedBox(height: gap),
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 5, child: _recentOrders(wide: true)),
                SizedBox(width: gap),
                Expanded(flex: 3, child: _salesChart()),
              ],
            )
          else ...[
            _salesChart(),
            SizedBox(height: gap),
            _recentOrders(wide: false),
          ],
        ],
      );
    },
  );

  Widget _panel({required Widget child}) => Material(
    color: BusinessBrand.runtimeCard,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: const BorderSide(color: BusinessBrand.border),
    ),
    clipBehavior: Clip.antiAlias,
    child: child,
  );

  Widget _taskList({required bool compact}) => _panel(
    child: Column(
      children: [
        for (var i = 0; i < tasks.length; i++) ...[
          if (i > 0) const Divider(height: 1, color: BusinessBrand.border),
          _taskRow(tasks[i], primary: i == 0, compact: compact),
        ],
      ],
    ),
  );

  Widget _taskRow(
    AdminHomeTask task, {
    required bool primary,
    required bool compact,
  }) {
    final label = Text(task.action, maxLines: 1, softWrap: false);
    final style = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size(compact ? 74 : 128, 44)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 12),
      ),
    );
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: compact ? 13 : 18, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: BusinessBrand.pastel(task.accent, strength: .14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(task.icon, size: 22, color: task.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.title,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.4,
                    fontWeight: FontWeight.w700,
                    color: BusinessBrand.ink,
                  ),
                ),
                Text(
                  task.detail,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: BusinessBrand.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (primary)
            FilledButton(onPressed: task.onTap, style: style, child: label)
          else
            OutlinedButton(onPressed: task.onTap, style: style, child: label),
        ],
      ),
    );
  }

  Widget _amount(num? value, {double size = 19, Color color = BusinessBrand.ink}) {
    if (value == null) {
      return const Text(
        'غير متوفر',
        style: TextStyle(fontSize: 14, color: BusinessBrand.muted),
      );
    }
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Text.rich(
        TextSpan(
          text: BusinessFormat.grouped(value),
          children: [
            TextSpan(
              text: ' د.ع',
              style: TextStyle(
                fontSize: math.max(12, size * .5),
                fontWeight: FontWeight.w500,
                color: BusinessBrand.muted,
              ),
            ),
          ],
        ),
        maxLines: 1,
        style: TextStyle(
          fontSize: size,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }

  Widget _money({required bool wide}) {
    final weekSales = salesByDay.fold<num>(0, (sum, value) => sum + value);
    Widget row(String label, String hint, num? value, Color color) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: BusinessBrand.ink,
                  ),
                ),
                Text(
                  hint,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: BusinessBrand.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: _amount(value, color: color),
            ),
          ),
        ],
      ),
    );
    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'ربحك بآخر 7 أيام',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: BusinessBrand.muted,
                  ),
                ),
                _amount(weekProfit, size: wide ? 36 : 32),
                Text(
                  'من مبيعات مستلمة قيمتها ${BusinessFormat.grouped(weekSales)}',
                  style: const TextStyle(
                    fontSize: 13,
                    color: BusinessBrand.muted,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: BusinessBrand.border),
          row('إلك', 'عند المندوبين والمكتبات', owedToPlatform, _tealText),
          const Divider(height: 1, color: BusinessBrand.border),
          row('عليك', 'للمدرسين وموردي الكتب', owedByPlatform, _redText),
          const Divider(height: 1, color: BusinessBrand.border),
          row(
            'كل المبيعات',
            'المستلمة بس، بدون التوصيل',
            totalSales,
            BusinessBrand.ink,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
            child: OutlinedButton(
              onPressed: onOpenFinance,
              child: const Text('افتح المالية'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stages({required bool wide}) {
    int count(String filter) =>
        BusinessOrderList.select(groupedOrders, filter: filter).length;
    final stages = [
      ('جديد', 'new', _amber),
      ('تجهيز', 'preparing', _blue),
      ('جاهز', 'ready', BusinessBrand.teal),
      ('بالطريق', 'delivering', _blue),
    ];
    final open = count('active');
    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => onOpenOrders('active'),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 13, 18, 4),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'الطلبات المفتوحة',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: BusinessBrand.ink,
                      ),
                    ),
                  ),
                  Text(
                    '$open',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: BusinessBrand.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Row(
            children: [
              for (final (label, filter, color) in stages)
                Expanded(
                  child: InkWell(
                    onTap: () => onOpenOrders(filter),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: wide ? 18 : 4,
                        vertical: 12,
                      ),
                      child: Column(
                        crossAxisAlignment: wide
                            ? CrossAxisAlignment.start
                            : CrossAxisAlignment.center,
                        children: [
                          Text(
                            '${count(filter)}',
                            style: TextStyle(
                              fontSize: wide ? 28 : 24,
                              height: 1.3,
                              fontWeight: FontWeight.w800,
                              color: BusinessBrand.ink,
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    color: BusinessBrand.muted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _panelTitle(String title, {Widget? trailing}) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(18, 6, 8, 6),
    child: SizedBox(
      height: 44,
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: BusinessBrand.ink,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    ),
  );

  Widget _salesChart() {
    final maximum = salesByDay.fold<num>(0, math.max);
    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _panelTitle(
            'المبيعات المستلمة',
            trailing: const Padding(
              padding: EdgeInsetsDirectional.only(end: 10),
              child: Text(
                'بالألف دينار',
                style: TextStyle(fontSize: 12.5, color: BusinessBrand.muted),
              ),
            ),
          ),
          const Divider(height: 1, color: BusinessBrand.border),
          if (maximum <= 0)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 18, vertical: 34),
              child: Text(
                'ماكو طلبات مستلمة بآخر 7 أيام',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: BusinessBrand.muted),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
              child: SizedBox(
                height: 208,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < salesByDay.length; i++)
                      Expanded(child: _bar(i, maximum)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  static String _thousands(num value) {
    final text = (value / 1000).toStringAsFixed(1);
    return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
  }

  Widget _bar(int index, num maximum) {
    final value = salesByDay[index];
    final isToday = index == salesByDay.length - 1;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              _thousands(value),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: isToday ? _tealText : BusinessBrand.ink,
              ),
            ),
          ),
          const SizedBox(height: 5),
          Container(
            width: 34,
            height: value <= 0 ? 2 : math.max(6, 150 * value / maximum),
            decoration: BoxDecoration(
              color: isToday ? BusinessBrand.teal : const Color(0xFFB9C8DA),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 20,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                BusinessDashboardInsights.weekdayLabel(now, index),
                style: const TextStyle(fontSize: 12.5, color: BusinessBrand.muted),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Color _statusColor(String status) => switch (status) {
    'new' || 'pending' || 'pending_admin' => _amber,
    'ready' => BusinessBrand.teal,
    'cancelled' || 'canceled' || 'rejected' => BusinessBrand.danger,
    'completed' || 'delivered' || 'done' => const Color(0xFF8292A6),
    _ => _blue,
  };

  Widget _statusChip(String status) {
    final color = _statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: BusinessBrand.pastel(color, strength: .15),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        statusLabel(status),
        maxLines: 1,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: Color.lerp(color, Colors.black, .42),
        ),
      ),
    );
  }

  Widget _recentOrders({required bool wide}) {
    final rows = groupedOrders.take(5).toList();
    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _panelTitle(
            'آخر الطلبات',
            trailing: TextButton(
              onPressed: () => onOpenOrders('all'),
              child: const Text('كل الطلبات'),
            ),
          ),
          const Divider(height: 1, color: BusinessBrand.border),
          if (rows.isEmpty)
            const Padding(
              padding: EdgeInsets.all(30),
              child: Text(
                'ماكو طلبات بعد',
                textAlign: TextAlign.center,
                style: TextStyle(color: BusinessBrand.muted),
              ),
            ),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: BusinessBrand.border),
            _orderRow(rows[i], wide: wide),
          ],
        ],
      ),
    );
  }

  Widget _orderRow(Map<String, dynamic> order, {required bool wide}) {
    final items = BusinessOrderList.items(order);
    final title = items.length == 1
        ? '${items.first['title'] ?? 'طلب'}'
        : '${items.first['title'] ?? 'طلب'} +${items.length - 1}';
    final number = '${order['order_number'] ?? order['id'] ?? ''}';
    final area = '${order['delivery_area'] ?? ''}'.trim();
    final place = area.isEmpty ? 'استلام من مكتبة' : area;
    const strong = TextStyle(
      fontSize: 14.5,
      fontWeight: FontWeight.w700,
      color: BusinessBrand.ink,
    );
    const soft = TextStyle(fontSize: 12.5, color: BusinessBrand.muted);
    Widget text(String value, TextStyle style) =>
        Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: style);

    return InkWell(
      onTap: () => onOpenOrder(order),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  text('${order['student_name'] ?? 'طالب غير محدد'}', strong),
                  text(wide ? place : title, soft),
                ],
              ),
            ),
            if (wide) ...[
              const SizedBox(width: 12),
              Expanded(
                flex: 4,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    text(title, const TextStyle(
                      fontSize: 14, color: BusinessBrand.ink)),
                    text(number, soft),
                  ],
                ),
              ),
            ],
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(BusinessFormat.money(order['total']), style: strong),
                const SizedBox(height: 4),
                _statusChip('${order['status'] ?? ''}'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
