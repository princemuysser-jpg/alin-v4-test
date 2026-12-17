import 'package:flutter_test/flutter_test.dart';
import 'package:alin_business/core/business_dashboard_insights.dart';
import 'package:alin_business/core/business_format.dart';

void main() {
  test('activity includes only last seven calendar days and ignores unknown dates', () {
    final today = DateTime(2026, 11, 19);
    String isoFor(int daysAgo) =>
        DateTime(2026, 11, 19).subtract(Duration(days: daysAgo)).toUtc().toIso8601String();

    final grouped = <Map<String, dynamic>>[
      {'created_at': isoFor(6)},
      {'created_at': isoFor(0)},
      {'created_at': isoFor(0)},
      {'created_at': isoFor(7)},
      {'created_at': 'bad-value'},
      {'created_at': null},
    ];
    expect(BusinessDashboardInsights.ordersByDay(grouped, today: today),
      [1, 0, 0, 0, 0, 0, 2]);
    expect(BusinessDashboardInsights.dayLabel(today, 0), '13/11');
    expect(BusinessDashboardInsights.dayLabel(today, 6), '19/11');
  });

  test('empty recent snapshot renders all zero chart values', () {
    expect(BusinessDashboardInsights.ordersByDay(
      <Map<String, dynamic>>[], today: DateTime(2026, 11, 19)),
      List<int>.filled(7, 0));
  });

  Map<String, dynamic> row(String status, {
    num total = 0, num fee = 0, num profit = 0, DateTime? at,
    String? courier, String type = 'home_delivery',
  }) => {
    'id': '$status$total', 'status': status, 'total': total,
    'delivery_fee': fee, 'platform_profit': profit,
    'fulfillment_type': type, 'courier_id': courier,
    'created_at': (at ?? DateTime(2026, 12, 18, 9)).toIso8601String(),
    'updated_at': (at ?? DateTime(2026, 12, 18, 9)).toIso8601String(),
  };

  test('sales count delivered goods only, without delivery fees', () {
    final rows = [
      row('completed', total: 8000, fee: 3000),
      row('delivered', total: 7000),
      row('cancelled', total: 50000),
      row('rejected', total: 40000),
      row('new', total: 30000),
      row('out_for_delivery', total: 20000),
    ];
    expect(BusinessDashboardInsights.deliveredSales(rows), 12000);
  });

  test('daily sales and week profit use the delivery date', () {
    final today = DateTime(2026, 12, 18, 23);
    final rows = [
      row('completed', total: 5000, profit: 1500, at: DateTime(2026, 12, 18, 1)),
      row('completed', total: 7000, profit: 2100, at: DateTime(2026, 12, 12, 23)),
      row('completed', total: 9000, profit: 2700, at: DateTime(2026, 12, 11, 23)),
      {
        ...row('completed', total: 4000, profit: 1000, at: DateTime(2026, 11, 1)),
        'delivered_at': DateTime(2026, 12, 17, 12).toIso8601String(),
      },
      row('new', total: 6000, profit: 999, at: DateTime(2026, 12, 18, 1)),
    ];
    expect(BusinessDashboardInsights.deliveredSalesByDay(rows, today: today),
      [7000, 0, 0, 0, 0, 4000, 5000]);
    expect(BusinessDashboardInsights.weekPlatformProfit(rows, today: today), 4600);
    expect(BusinessDashboardInsights.weekdayLabel(today, 6), 'اليوم');
    expect(BusinessDashboardInsights.weekdayLabel(today, 5), 'الخميس');
  });

  test('home tasks pick only orders that still need action', () {
    final now = DateTime(2026, 12, 18, 12);
    final waiting = BusinessDashboardInsights.waitingForCourier([
      row('new', total: 1),
      row('new', total: 2, courier: 'C1'),
      row('new', total: 3, type: 'pickup'),
      row('completed', total: 4),
    ]);
    expect(waiting.map((e) => e['total']), [1]);

    final old = DateTime(2026, 12, 15, 12);
    expect(BusinessDashboardInsights.staleReady([
      row('ready', total: 1, at: old), row('ready', total: 2, at: now),
    ], now: now).map((e) => e['total']), [1]);
    expect(BusinessDashboardInsights.recentlyRejected([
      row('rejected', total: 1, at: DateTime(2026, 12, 17)),
      row('rejected', total: 2, at: DateTime(2026, 12, 1)),
      row('cancelled', total: 3, at: now),
    ], now: now).map((e) => e['total']), [1]);
  });

  test('money is grouped by thousands', () {
    expect(BusinessFormat.money(246000), '246,000 د.ع');
    expect(BusinessFormat.money('1500000.4'), '1,500,000 د.ع');
    expect(BusinessFormat.money(-4500), '-4,500 د.ع');
    expect(BusinessFormat.money(null), '0 د.ع');
    expect(BusinessFormat.money(999), '999 د.ع');
  });
}
