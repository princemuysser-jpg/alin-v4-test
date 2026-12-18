/// What a teacher wants to know at a glance, from their own rows.
class TeacherBookletSales {
  final String title;
  final num copies;
  final num profit;

  const TeacherBookletSales(this.title, this.copies, this.profit);
}

class TeacherSummary {
  final int published;
  final int inReview;
  final List<Map<String, dynamic>> rejected;
  final num copiesThisMonth;
  final num profitThisMonth;
  final num earned;
  final num paid;
  final List<TeacherBookletSales> top;
  final List<Map<String, dynamic>> recent;

  const TeacherSummary({
    required this.published,
    required this.inReview,
    required this.rejected,
    required this.copiesThisMonth,
    required this.profitThisMonth,
    required this.earned,
    required this.paid,
    required this.top,
    required this.recent,
  });

  /// Earned minus paid, never below zero.
  num get balance => earned - paid < 0 ? 0 : earned - paid;

  static const doneStatuses = {
    'completed', 'delivered', 'done', 'received', 'settled',
  };

  static num _n(dynamic v) => num.tryParse('${v ?? ''}') ?? 0;

  static bool isDone(Map<String, dynamic> o) =>
      doneStatuses.contains('${o['status']}'.toLowerCase());

  static bool isPublished(Map<String, dynamic> b) =>
      b['is_published'] == true ||
      b['published'] == true ||
      '${b['publish_status']}'.toLowerCase() == 'published';

  static bool isRejected(Map<String, dynamic> b) =>
      !isPublished(b) &&
      '${b['status'] ?? ''} ${b['publish_status'] ?? ''}'
          .toLowerCase()
          .contains('reject');

  static DateTime? _date(Map<String, dynamic> o) => DateTime.tryParse(
    '${o['updated_at'] ?? o['created_at'] ?? ''}',
  )?.toLocal();

  static TeacherSummary build({
    required List<Map<String, dynamic>> booklets,
    required List<Map<String, dynamic>> orders,
    required List<Map<String, dynamic>> settlements,
    required DateTime now,
  }) {
    final done = orders.where(isDone).toList();
    num copiesMonth = 0, profitMonth = 0, earned = 0;
    final byTitle = <String, List<num>>{};
    for (final o in done) {
      final qty = _n(o['qty']) > 0 ? _n(o['qty']) : 1;
      final profit = _n(o['teacher_profit']);
      earned += profit;
      final d = _date(o);
      if (d != null && d.year == now.year && d.month == now.month) {
        copiesMonth += qty;
        profitMonth += profit;
      }
      final title = '${o['title'] ?? ''}'.trim();
      final key = title.isEmpty || title == 'null' ? 'ملزمة' : title;
      final acc = byTitle.putIfAbsent(key, () => [0, 0]);
      acc[0] += qty;
      acc[1] += profit;
    }
    final top = [
      for (final e in byTitle.entries) TeacherBookletSales(e.key, e.value[0], e.value[1]),
    ]..sort((a, b) => b.copies.compareTo(a.copies));

    final paid = settlements
        .where((s) => const {'paid', 'received'}.contains('${s['status']}'.toLowerCase()))
        .fold<num>(0, (sum, s) => sum + _n(s['amount']));

    final recent = [...done]
      ..sort((a, b) => '${b['updated_at'] ?? b['created_at'] ?? ''}'
          .compareTo('${a['updated_at'] ?? a['created_at'] ?? ''}'));

    final published = booklets.where(isPublished).length;
    final rejected = booklets.where(isRejected).toList();
    return TeacherSummary(
      published: published,
      inReview: booklets.length - published - rejected.length,
      rejected: rejected,
      copiesThisMonth: copiesMonth,
      profitThisMonth: profitMonth,
      earned: earned,
      paid: paid,
      top: top.take(5).toList(),
      recent: recent.take(5).toList(),
    );
  }
}
