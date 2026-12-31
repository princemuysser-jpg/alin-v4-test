/// Where the picture of a store section is kept in the `settings` table.
///
/// The store app and the dashboard must agree on these names, and both must
/// match the ones the old website used, so pictures chosen there still show.
/// The same file exists in flutter_app and flutter_business.
class CategoryIconKey {
  const CategoryIconKey._();

  static const prefix = 'store_category_icon_';
  static const deals = '${prefix}deal';

  /// The three original sections have a name of their own; every other section
  /// (books, bags...) is kept under its id, even when its type is stationery.
  static String of({required String id, required String type, required String name}) {
    final t = _type(type);
    if (id == '__deals__' || t == 'deal') return deals;
    const byId = {
      'CAT-BOOKLETS': 'booklet',
      'CAT-STATIONERY': 'stationery',
      'CAT-GIFTS': 'gift',
    };
    const byName = {'booklet': 'ملازم', 'stationery': 'قرطاسية', 'gift': 'هدايا'};
    final builtin = byId[id] ?? (byName[t] == name.trim() ? t : null);
    return builtin != null ? '$prefix$builtin' : '${prefix}category:$id';
  }

  static String _type(String value) {
    final type = value.trim().toLowerCase();
    if (type == 'booklets') return 'booklet';
    if (type == 'gifts') return 'gift';
    if (type == 'stationary') return 'stationery';
    return type;
  }
}
