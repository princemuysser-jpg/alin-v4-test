/// One supplier the courier must visit for a delivery, with what is ready.
class SupplierStop {
  final String name;
  final String phone;
  final String area;
  final String landmark;
  final List<String> ready;
  final List<String> waiting;
  final List<String> unavailable;
  final String note;

  const SupplierStop({
    required this.name,
    required this.phone,
    required this.area,
    required this.landmark,
    required this.ready,
    required this.waiting,
    required this.unavailable,
    this.note = '',
  });

  /// Key under which an order row carries its supplier details.
  static const field = '_supplier_info';

  bool get allReady => waiting.isEmpty && unavailable.isEmpty && ready.isNotEmpty;

  /// Nothing to collect here: every item is out.
  bool get skip => waiting.isEmpty && ready.isEmpty && unavailable.isNotEmpty;

  String get address => [area, landmark].where((e) => e.isNotEmpty).join('، ');

  String get stateLabel => skip
      ? 'لا تروحله، المادة ما موجودة'
      : unavailable.isNotEmpty
      ? 'بعض المواد ما موجودة'
      : allReady
      ? 'جاهز للاستلام'
      : ready.isNotEmpty
      ? 'جاهز ${ready.length} من ${ready.length + waiting.length}'
      : 'بعده يجهّز';

  static String _text(dynamic v) {
    final t = '${v ?? ''}'.trim();
    return t == 'null' ? '' : t;
  }

  /// Puts each supplier detail row on its order.
  static void attach(
    List<Map<String, dynamic>> orders,
    List<Map<String, dynamic>> info,
  ) {
    final byOrder = {for (final row in info) '${row['order_id']}': row};
    for (final order in orders) {
      final row = byOrder['${order['id']}'];
      if (row != null) order[field] = row;
    }
  }

  static bool anyUnavailable(Iterable<Map<String, dynamic>> items) => items.any(
    (e) => e[field] is Map && (e[field] as Map)['supplier_status'] == 'unavailable' &&
        !const {'cancelled', 'canceled', 'rejected', 'completed', 'delivered'}
            .contains(_text(e['status'])),
  );

  static List<SupplierStop> of(Iterable<Map<String, dynamic>> items) {
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final item in items) {
      if (item[field] is! Map) continue;
      if (const {'cancelled', 'canceled', 'rejected'}.contains(_text(item['status']))) {
        continue;
      }
      final info = Map<String, dynamic>.from(item[field] as Map);
      groups.putIfAbsent(_text(info['supplier_id']), () => []).add(info);
    }
    return groups.values.map((rows) {
      List<String> titles(String? state) => rows
          .where((r) => state == null
              ? _text(r['supplier_status']).isEmpty
              : _text(r['supplier_status']) == state)
          .map((r) => _text(r['title']))
          .toList();
      final first = rows.first;
      return SupplierStop(
        name: _text(first['name']),
        phone: _text(first['phone']),
        area: _text(first['area']),
        landmark: _text(first['landmark']),
        ready: titles('ready'),
        waiting: titles(null),
        unavailable: titles('unavailable'),
        note: rows.map((r) => _text(r['supplier_note'])).where((e) => e.isNotEmpty).join('، '),
      );
    }).toList();
  }
}
