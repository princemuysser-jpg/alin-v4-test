/// Who owes whom, worked out from the official finance service.
///
/// Teachers are paid by the platform ("عليك"). Libraries, couriers and
/// printers hand collected cash to the platform ("إلك"). This matches the
/// settlement service, which marks teacher receipts as "paid" and the others
/// as "received".
enum MoneyDirection { toYou, byYou }

class FinanceParty {
  final String id;
  final String role;
  final String name;
  final String area;
  final Map<String, dynamic> account;

  const FinanceParty({
    required this.id,
    required this.role,
    required this.name,
    required this.area,
    required this.account,
  });

  /// The role name the finance service expects.
  String get financeRole => BusinessFinanceParties.financeRole(role);

  String get key => '$financeRole:$id';

  MoneyDirection get direction => BusinessFinanceParties.direction(role);
}

/// One party with an amount still open.
class FinanceBalance {
  final FinanceParty party;
  final num remaining;

  const FinanceBalance(this.party, this.remaining);
}

class BusinessFinanceParties {
  static const roles = {'teacher', 'library', 'courier', 'delegate', 'printer'};

  static String financeRole(String role) => role == 'courier' ? 'delegate' : role;

  static MoneyDirection direction(String role) =>
      role == 'teacher' ? MoneyDirection.byYou : MoneyDirection.toYou;

  static bool hasBalance(String role) => roles.contains(role);

  static String keyOf(Map<String, dynamic> account) =>
      '${financeRole('${account['role']}')}:${account['id']}';

  static List<FinanceParty> fromAccounts(List<Map<String, dynamic>> accounts) =>
      accounts
          .where((a) =>
              a['deleted_at'] == null &&
              '${a['id'] ?? ''}'.isNotEmpty &&
              hasBalance('${a['role']}'))
          .map((a) => FinanceParty(
                id: '${a['id']}',
                role: '${a['role']}',
                name: _text(a['name'], 'بدون اسم'),
                area: _text(a['area'], ''),
                account: a,
              ))
          .toList();

  /// Open balances in one direction, biggest first. Parties whose balance
  /// did not load are left out here; the screen says so separately.
  static List<FinanceBalance> open(
    List<FinanceParty> parties,
    Map<String, Map<String, dynamic>> summaries,
    MoneyDirection direction,
  ) {
    final rows = <FinanceBalance>[];
    for (final party in parties) {
      if (party.direction != direction) continue;
      final summary = summaries[party.key];
      if (summary == null) continue;
      final value = remaining(summary);
      if (value > 0) rows.add(FinanceBalance(party, value));
    }
    rows.sort((a, b) => b.remaining.compareTo(a.remaining));
    return rows;
  }

  static num remaining(Map<String, dynamic> summary) =>
      number(summary['remaining']);

  /// Book-supply money owed to printers, biggest first.
  static List<Map<String, dynamic>> openSuppliers(
    List<Map<String, dynamic>> suppliers,
  ) {
    final rows = suppliers
        .where((s) => number(s['pending_amount']) > 0)
        .toList();
    rows.sort((a, b) =>
        number(b['pending_amount']).compareTo(number(a['pending_amount'])));
    return rows;
  }

  /// Copies sold per booklet, counting delivered orders only.
  static Map<String, num> bookletCopiesSold(
    List<Map<String, dynamic>> orders,
    Set<String> deliveredStatuses,
  ) {
    final sold = <String, num>{};
    for (final order in orders) {
      if ('${order['kind']}' != 'booklet') continue;
      if (!deliveredStatuses.contains('${order['status']}')) continue;
      final id = '${order['item_id'] ?? ''}';
      if (id.isEmpty) continue;
      final qty = number(order['qty']);
      sold[id] = (sold[id] ?? 0) + (qty > 0 ? qty : 1);
    }
    return sold;
  }

  /// The platform's share of one copy, before printing costs.
  static num platformShare(Map<String, dynamic> booklet) =>
      number(booklet['price']) * number(booklet['platform_share_percent']) / 100;

  static String bookletStatus(Map<String, dynamic> booklet) {
    final status = '${booklet['publish_status'] ?? ''}';
    if (status == 'review' || status == 'pending') return 'review';
    if (status == 'published' ||
        booklet['published'] == true ||
        booklet['is_published'] == true) {
      return 'published';
    }
    if (status == 'rejected') return 'rejected';
    if (status == 'hidden' || status == 'archived') return 'hidden';
    return 'draft';
  }

  static String bookletStatusLabel(String status) => switch (status) {
    'review' => 'تنتظر مراجعتك',
    'published' => 'منشورة',
    'rejected' => 'مرفوضة',
    'hidden' => 'مخفية',
    _ => 'مسودة',
  };

  static String receiptKind(Map<String, dynamic> settlement) =>
      switch ('${settlement['status']}') {
        'received' => 'استلام',
        'paid' => 'دفع',
        'reversed' || 'cancelled' => 'ملغي',
        _ => '${settlement['status'] ?? ''}',
      };

  static String roleLabel(String role) => switch (role) {
    'teacher' => 'مدرس',
    'library' => 'مكتبة',
    'courier' || 'delegate' => 'مندوب',
    'printer' => 'مطبعة',
    'supplier' => 'مورّد',
    'accountant' => 'محاسب',
    'admin' => 'إدارة',
    _ => role,
  };

  static num number(dynamic value) => num.tryParse('${value ?? ''}') ?? 0;

  static String _text(dynamic value, String fallback) {
    final text = '${value ?? ''}'.trim();
    return text.isEmpty || text == 'null' ? fallback : text;
  }
}
