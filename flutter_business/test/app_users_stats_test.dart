import 'package:alin_business/widgets/app_users_stats.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('app users numbers are read from the server answer', () {
    final s = AppUsersStats.fromJson({
      'total': 377,
      'android': 301,
      'ios': '76',
      'active_7d': 210,
      'new_7d': 18,
      'days': [
        {'day': '2026-12-20', 'new': 3, 'total': 374},
        {'day': '2026-12-21', 'new': 3, 'total': 377},
      ],
    });
    expect(s.total, 377);
    expect(s.ios, 76);
    expect(s.days.length, 2);
    expect(s.days.last.day, DateTime(2026, 12, 21));
    expect(s.days.first.added, 3);
  });

  test('missing fields do not break the card', () {
    final s = AppUsersStats.fromJson({});
    expect(s.total, 0);
    expect(s.days, isEmpty);
  });

  test('numbers are grouped', () {
    expect(groupedCount(377), '377');
    expect(groupedCount(12500), '12,500');
    expect(groupedCount(1234567), '1,234,567');
  });
}
