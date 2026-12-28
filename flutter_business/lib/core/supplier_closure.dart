/// A supplier shop that is closed until [reopenOn] (that day it is open).
class SupplierClosure {
  final String supplierId;
  final DateTime reopenOn;
  final String note;

  const SupplierClosure({
    required this.supplierId,
    required this.reopenOn,
    this.note = '',
  });

  static SupplierClosure? fromRow(Map<String, dynamic> row) {
    final day = DateTime.tryParse('${row['reopen_on'] ?? ''}');
    if (day == null) return null;
    final note = '${row['note'] ?? ''}'.trim();
    return SupplierClosure(
      supplierId: '${row['supplier_id'] ?? ''}',
      reopenOn: DateTime(day.year, day.month, day.day),
      note: note == 'null' ? '' : note,
    );
  }

  static const _days = [
    'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد',
  ];

  /// «الأربعاء 12/30», readable without a calendar.
  static String dayLabel(DateTime d) => '${_days[d.weekday - 1]} ${d.month}/${d.day}';

  String get label => 'مسدود، يفتح ${dayLabel(reopenOn)}';
}
