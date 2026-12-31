import 'package:alin_business/core/banner_schedule.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 12, 31, 17, 20); // 20:20 in Baghdad
  Map<String, dynamic> row(String? from, String? to, {bool on = true}) => {
        'active': on, 'status': on ? 'active' : 'inactive',
        'starts_at': from, 'ends_at': to,
      };

  test('an active banner whose end day passed counts as ended', () {
    final old = row('2026-08-15T00:00:00+00:00', '2026-09-01T00:00:00+00:00');
    expect(BannerSchedule.stateOf(old, now), BannerState.ended);
    expect(BannerSchedule.isPast(old, now), isTrue);
    expect(BannerSchedule.fromRow(old).range, 'من 2026/8/15 لحد 2026/9/1');
  });

  test('showing, scheduled and off', () {
    expect(BannerSchedule.stateOf(row(null, null), now), BannerState.showing);
    expect(BannerSchedule.stateOf(row('2027-01-05T21:00:00Z', null), now), BannerState.scheduled);
    expect(BannerSchedule.stateOf(row(null, null, on: false), now), BannerState.off);
  });

  test('days are Baghdad days and the end day is included', () {
    final s = BannerSchedule(start: DateTime(2026, 12, 31), end: DateTime(2027, 1, 6));
    final saved = s.toRow();
    expect(saved['starts_at'], '2026-12-30T21:00:00.000Z');
    expect(saved['ends_at'], '2027-01-06T20:59:59.000Z');
    final back = BannerSchedule.fromRow(saved);
    expect(back.start, s.start);
    expect(back.end, s.end);
    final live = {'active': true, 'status': 'active', ...saved};
    expect(BannerSchedule.stateOf(live, now), BannerState.showing);
    expect(BannerSchedule.stateOf(live, DateTime.utc(2027, 1, 6, 20)), BannerState.showing);
    expect(BannerSchedule.stateOf(live, DateTime.utc(2027, 1, 6, 21)), BannerState.ended);
  });

  test('today changes at midnight in Baghdad', () {
    expect(BannerSchedule.today(DateTime.utc(2026, 12, 31, 20, 59)), DateTime(2026, 12, 31));
    expect(BannerSchedule.today(DateTime.utc(2026, 12, 31, 21)), DateTime(2027, 1, 1));
  });

  test('bad ranges are explained', () {
    expect(BannerSchedule(start: DateTime(2027, 1, 5), end: DateTime(2027, 1, 1)).problem(now), contains('قبل'));
    expect(BannerSchedule(end: DateTime(2026, 12, 30)).problem(now), contains('فات'));
    expect(BannerSchedule(end: DateTime(2026, 12, 31)).problem(now), isNull);
  });
}
