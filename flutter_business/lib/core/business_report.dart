import 'business_order_list.dart';

/// A ranked line in a report: a booklet, a library, a courier or an area.
class ReportRank {
  final String key;
  final String label;
  final num count;
  final num sales;

  const ReportRank(this.key, this.label, this.count, this.sales);
}

class ReportBar {
  final String label;
  final num value;

  const ReportBar(this.label, this.value);
}

/// Figures for one period, built from the manager's order rows.
///
/// Uses the same rules as the home page: a sale is delivered goods without
/// the delivery fee, counted on the day it was delivered; profit is the
/// platform profit stored on those delivered rows.
class BusinessReport {
  final String period;
  final num sales;
  final num profit;
  final num deliveryFees;
  final int ordersPlaced;
  final int ordersDelivered;
  final int ordersCancelled;
  final num bookletSales;
  final num productSales;
  final List<ReportBar> bars;
  final List<ReportRank> topItems;
  final List<ReportRank> topLibraries;
  final List<ReportRank> topCouriers;
  final List<ReportRank> topAreas;
  final List<ReportRank> cancelReasons;

  const BusinessReport({
    required this.period,
    required this.sales,
    required this.profit,
    required this.deliveryFees,
    required this.ordersPlaced,
    required this.ordersDelivered,
    required this.ordersCancelled,
    required this.bookletSales,
    required this.productSales,
    required this.bars,
    required this.topItems,
    required this.topLibraries,
    required this.topCouriers,
    required this.topAreas,
    required this.cancelReasons,
  });

  static const periods = ['today', 'week', 'month', 'all'];

  static String periodLabel(String period) => switch (period) {
    'today' => 'اليوم',
    'week' => 'آخر 7 أيام',
    'month' => 'هذا الشهر',
    _ => 'كل الفترات',
  };

  /// Share of closed orders that were delivered, or null with none closed.
  double? get deliveryRate {
    final closed = ordersDelivered + ordersCancelled;
    return closed == 0 ? null : ordersDelivered / closed;
  }

  num? get averageOrder =>
      ordersDelivered == 0 ? null : sales / ordersDelivered;

  static const _months = [
    'كانون٢', 'شباط', 'آذار', 'نيسان', 'أيار', 'حزيران', 'تموز', 'آب',
    'أيلول', 'تشرين١', 'تشرين٢', 'كانون١',
  ];

  static num _n(dynamic value) => num.tryParse('${value ?? ''}') ?? 0;

  static DateTime? _date(dynamic raw) =>
      raw == null ? null : DateTime.tryParse('$raw')?.toLocal();

  static DateTime? deliveredOn(Map<String, dynamic> row) =>
      _date(row['delivered_at'] ?? row['completed_at']) ??
      _date(row['updated_at']) ??
      _date(row['created_at']);

  static DateTime? createdOn(Map<String, dynamic> row) =>
      _date(row['created_at']);

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  /// First day included in [period], or null for all time.
  static DateTime? startOf(String period, DateTime now) {
    final today = _day(now);
    return switch (period) {
      'today' => today,
      'week' => today.subtract(const Duration(days: 6)),
      'month' => DateTime(now.year, now.month),
      _ => null,
    };
  }

  static bool _inside(DateTime? date, DateTime? start, DateTime now) {
    if (start == null) return true;
    if (date == null) return false;
    return !date.isBefore(start) && !date.isAfter(now.add(const Duration(days: 1)));
  }

  static bool _isBooklet(Map<String, dynamic> row) =>
      '${row['kind'] ?? ''}'.toLowerCase().contains('book');

  static num merchandise(Map<String, dynamic> row) {
    final value = _n(row['total']) - _n(row['delivery_fee']);
    return value < 0 ? 0 : value;
  }

  static String groupKey(Map<String, dynamic> row) {
    final group = '${row['checkout_group_id'] ?? ''}'.trim();
    if (group.isNotEmpty && group != 'null') return 'g:$group';
    return 'o:${row['id'] ?? row['order_number'] ?? row.hashCode}';
  }

  static bool _delivered(Map<String, dynamic> row) =>
      BusinessOrderList.deliveredStatuses.contains('${row['status']}');

  static const _cancelled = {'cancelled', 'canceled', 'rejected'};

  static String _text(dynamic value) {
    final text = '${value ?? ''}'.trim();
    return text == 'null' ? '' : text;
  }

  static BusinessReport build(
    List<Map<String, dynamic>> orders, {
    required String period,
    required DateTime now,
    String Function(String id)? nameOf,
  }) {
    final start = startOf(period, now);
    final name = nameOf ?? (id) => id;

    num sales = 0, profit = 0, fees = 0, booklets = 0, products = 0;
    final placed = <String>{};
    final deliveredGroups = <String>{};
    final groups = <String, List<Map<String, dynamic>>>{};
    final items = <String, _Acc>{};
    final libraries = <String, _Acc>{};
    final couriers = <String, _Acc>{};
    final areas = <String, _Acc>{};

    for (final row in orders) {
      final key = groupKey(row);
      if (_inside(createdOn(row), start, now)) {
        placed.add(key);
        groups.putIfAbsent(key, () => []).add(row);
      }
      if (!_delivered(row) || !_inside(deliveredOn(row), start, now)) continue;

      final value = merchandise(row);
      final qty = _n(row['qty']) > 0 ? _n(row['qty']) : 1;
      sales += value;
      profit += _n(row['platform_profit']);
      fees += _n(row['delivery_fee']);
      if (_isBooklet(row)) {
        booklets += value;
      } else {
        products += value;
      }
      deliveredGroups.add(key);

      final itemKey = _text(row['item_id']).isNotEmpty
          ? _text(row['item_id'])
          : _text(row['title']);
      if (itemKey.isNotEmpty) {
        items
            .putIfAbsent(itemKey, () => _Acc(_text(row['title']).isEmpty ? 'عنصر' : _text(row['title'])))
            .add(key, qty, value);
      }
      final library = _text(row['library_id']).isNotEmpty
          ? _text(row['library_id'])
          : _text(row['pickup_library_id']);
      if (library.isNotEmpty) {
        libraries.putIfAbsent(library, () => _Acc(name(library))).addGroup(key, value);
      }
      final courier = _text(row['courier_id']).isNotEmpty
          ? _text(row['courier_id'])
          : _text(row['delegate_id']);
      if (courier.isNotEmpty) {
        couriers.putIfAbsent(courier, () => _Acc(name(courier))).addGroup(key, value);
      }
      final area = _text(row['delivery_area']);
      if (area.isNotEmpty) {
        areas.putIfAbsent(area, () => _Acc(area)).addGroup(key, value);
      }
    }

    // A checkout counts as cancelled only when every item in it was.
    var cancelled = 0;
    final reasons = <String, _Acc>{};
    for (final rows in groups.values) {
      if (!rows.every((r) => _cancelled.contains('${r['status']}'))) continue;
      cancelled++;
      var reason = '';
      for (final r in rows) {
        reason = _text(r['cancellation_reason']);
        if (reason.isNotEmpty) break;
      }
      if (reason.isEmpty) {
        reason = rows.any((r) => '${r['status']}' == 'rejected')
            ? 'رفض المندوب أو المكتبة'
            : 'بدون سبب';
      }
      reasons.putIfAbsent(reason, () => _Acc(reason)).add('$cancelled', 1, 0);
    }

    return BusinessReport(
      period: period,
      sales: sales,
      profit: profit,
      deliveryFees: fees,
      ordersPlaced: placed.length,
      ordersDelivered: deliveredGroups.length,
      ordersCancelled: cancelled,
      bookletSales: booklets,
      productSales: products,
      bars: _bars(orders, period, now),
      topItems: _rank(items, byQty: true),
      topLibraries: _rank(libraries),
      topCouriers: _rank(couriers),
      topAreas: _rank(areas),
      cancelReasons: _rank(reasons, byQty: true),
    );
  }

  static List<ReportRank> _rank(Map<String, _Acc> source, {bool byQty = false}) {
    final rows = [
      for (final e in source.entries)
        ReportRank(e.key, e.value.label, byQty ? e.value.qty : e.value.groups.length, e.value.sales),
    ];
    rows.sort((a, b) {
      final c = b.count.compareTo(a.count);
      return c != 0 ? c : b.sales.compareTo(a.sales);
    });
    return rows.take(8).toList();
  }

  /// Delivered sales per bucket: days for a week or month, months for all time.
  static List<ReportBar> _bars(
    List<Map<String, dynamic>> orders,
    String period,
    DateTime now,
  ) {
    final today = _day(now);
    final List<DateTime> starts;
    final bool monthly = period == 'all';
    if (monthly) {
      starts = [
        for (var i = 11; i >= 0; i--) DateTime(now.year, now.month - i),
      ];
    } else if (period == 'month') {
      starts = [
        for (var d = 1; d <= now.day; d++) DateTime(now.year, now.month, d),
      ];
    } else {
      starts = [
        for (var i = 6; i >= 0; i--) today.subtract(Duration(days: i)),
      ];
    }
    final values = List<num>.filled(starts.length, 0);
    for (final row in orders) {
      if (!_delivered(row)) continue;
      final date = deliveredOn(row);
      if (date == null) continue;
      final index = monthly
          ? starts.indexWhere((s) => s.year == date.year && s.month == date.month)
          : starts.indexOf(_day(date));
      if (index >= 0) values[index] += merchandise(row);
    }
    return [
      for (var i = 0; i < starts.length; i++)
        ReportBar(
          monthly
              ? _months[starts[i].month - 1]
              : '${starts[i].day}/${starts[i].month}',
          values[i],
        ),
    ];
  }
}

class _Acc {
  final String label;
  final Set<String> groups = {};
  num qty = 0;
  num sales = 0;

  _Acc(this.label);

  void add(String group, num quantity, num value) {
    groups.add(group);
    qty += quantity;
    sales += value;
  }

  void addGroup(String group, num value) {
    groups.add(group);
    sales += value;
  }
}
