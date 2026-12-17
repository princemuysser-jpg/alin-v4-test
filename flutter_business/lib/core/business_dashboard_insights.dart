import 'business_order_list.dart';

/// Lightweight UI insights from a recent, capped order snapshot.
///
/// This is not an all-time report. Rows are already grouped by checkout to
/// prevent multiple items from being counted as separate customer orders.
class BusinessDashboardInsights {
  static List<int> ordersByDay(
    List<Map<String, dynamic>> groupedOrders, {
    required DateTime today,
  }) {
    final end = DateTime(today.year, today.month, today.day);
    final start = end.subtract(const Duration(days: 6));
    final counts = List<int>.filled(7, 0);

    for (final order in groupedOrders) {
      final raw = order['created_at'];
      if (raw == null) continue;
      final created = DateTime.tryParse('$raw');
      if (created == null) continue;
      final local = created.toLocal();
      final date = DateTime(local.year, local.month, local.day);
      if (date.isBefore(start) || date.isAfter(end)) continue;
      counts[date.difference(start).inDays]++;
    }
    return counts;
  }

  static String dayLabel(DateTime today, int offset) {
    final end = DateTime(today.year, today.month, today.day);
    final day = end.subtract(Duration(days: 6 - offset));
    return '${day.day}/${day.month}';
  }

  static num _number(dynamic value) => num.tryParse('$value') ?? 0;

  static bool isDelivered(Map<String, dynamic> row) =>
      BusinessOrderList.deliveredStatuses.contains('${row['status']}');

  /// Value of the goods only. The delivery fee is reported separately.
  static num merchandise(Map<String, dynamic> row) {
    final value = _number(row['total']) - _number(row['delivery_fee']);
    return value < 0 ? 0 : value;
  }

  /// All-time value of delivered goods. Open and cancelled orders are not sales.
  static num deliveredSales(Iterable<Map<String, dynamic>> rows) =>
      rows.where(isDelivered).fold<num>(0, (sum, row) => sum + merchandise(row));

  static int? _dayOffset(Map<String, dynamic> row, DateTime today) {
    final raw = row['delivered_at'] ?? row['completed_at'] ?? row['created_at'];
    final parsed = raw == null ? null : DateTime.tryParse('$raw')?.toLocal();
    if (parsed == null) return null;
    final end = DateTime.utc(today.year, today.month, today.day);
    final day = DateTime.utc(parsed.year, parsed.month, parsed.day);
    final offset = 6 - end.difference(day).inDays;
    return offset < 0 || offset > 6 ? null : offset;
  }

  /// Delivered goods per day for the last seven days, by delivery date.
  static List<num> deliveredSalesByDay(
    Iterable<Map<String, dynamic>> rows, {
    required DateTime today,
  }) {
    final values = List<num>.filled(7, 0);
    for (final row in rows.where(isDelivered)) {
      final offset = _dayOffset(row, today);
      if (offset != null) values[offset] += merchandise(row);
    }
    return values;
  }

  /// Platform profit on orders delivered in the last seven days.
  static num weekPlatformProfit(
    Iterable<Map<String, dynamic>> rows, {
    required DateTime today,
  }) => rows
      .where((row) => isDelivered(row) && _dayOffset(row, today) != null)
      .fold<num>(0, (sum, row) => sum + _number(row['platform_profit']));

  static String weekdayLabel(DateTime today, int offset) {
    if (offset == 6) return 'اليوم';
    const names = [
      'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد',
    ];
    final day = DateTime.utc(today.year, today.month, today.day)
        .subtract(Duration(days: 6 - offset));
    return names[day.weekday - 1];
  }

  static bool _isDelivery(Map<String, dynamic> order) =>
      const {'home_delivery', 'courier', 'delivery'}
          .contains('${order['fulfillment_type']}'.toLowerCase()) ||
      '${order['delivery_type']}'.toLowerCase() == 'courier';

  static bool _hasCourier(Map<String, dynamic> row) =>
      '${row['courier_id'] ?? row['delegate_id'] ?? ''}'.trim().isNotEmpty;

  /// Open home deliveries that nobody has been asked to deliver yet.
  static List<Map<String, dynamic>> waitingForCourier(
    List<Map<String, dynamic>> groupedOrders,
  ) => groupedOrders
      .where((order) =>
          _isDelivery(order) &&
          BusinessOrderList.items(order).any((row) =>
              BusinessOrderList.newStatuses.contains('${row['status']}') &&
              !_hasCourier(row)))
      .toList();

  static bool _olderThan(dynamic raw, DateTime now, Duration age) {
    final date = raw == null ? null : DateTime.tryParse('$raw');
    return date != null && now.difference(date) >= age;
  }

  /// Ready orders that have not moved for two days.
  static List<Map<String, dynamic>> staleReady(
    List<Map<String, dynamic>> groupedOrders, {
    required DateTime now,
  }) => groupedOrders
      .where((order) => BusinessOrderList.items(order).any((row) =>
          '${row['status']}' == 'ready' &&
          _olderThan(row['updated_at'] ?? row['created_at'], now,
              const Duration(days: 2))))
      .toList();

  /// Orders rejected in the last three days.
  static List<Map<String, dynamic>> recentlyRejected(
    List<Map<String, dynamic>> groupedOrders, {
    required DateTime now,
  }) => groupedOrders
      .where((order) => BusinessOrderList.items(order).any((row) {
            final raw = row['updated_at'] ?? row['created_at'];
            return '${row['status']}' == 'rejected' &&
                raw != null &&
                DateTime.tryParse('$raw') != null &&
                !_olderThan(raw, now, const Duration(days: 3));
          }))
      .toList();

  static List<Map<String, dynamic>> bookletsToReview(
    List<Map<String, dynamic>> booklets,
  ) => booklets
      .where((row) =>
          row['deleted_at'] == null &&
          const {'review', 'pending'}.contains('${row['publish_status']}'))
      .toList();

  static List<Map<String, dynamic>> lowStock(
    List<Map<String, dynamic>> products,
  ) => products
      .where((row) =>
          row['deleted_at'] == null &&
          '${row['status']}' == 'published' &&
          _number(row['stock']) <= _number(row['low_stock_limit']))
      .toList();
}
