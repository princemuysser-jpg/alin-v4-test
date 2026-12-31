/// Whether students see a banner right now, and why not.
enum BannerState { showing, scheduled, ended, off }

/// Start and end days of a store banner, counted on Baghdad's calendar.
///
/// The end day is included: a banner that ends on the 10th disappears at
/// midnight after the 10th. Rows made by the old website kept midnight UTC,
/// which is 3 am of the same day in Baghdad, so they read as the same day.
class BannerSchedule {
  final DateTime? start;
  final DateTime? end;

  const BannerSchedule({this.start, this.end});

  static const _baghdad = Duration(hours: 3);

  factory BannerSchedule.fromRow(Map<String, dynamic> row) => BannerSchedule(
        start: _day(row['starts_at']),
        end: _day(row['ends_at']),
      );

  static DateTime? _day(dynamic value) {
    final at = DateTime.tryParse('${value ?? ''}');
    if (at == null) return null;
    final local = at.toUtc().add(_baghdad);
    return DateTime(local.year, local.month, local.day);
  }

  static DateTime today([DateTime? now]) {
    final local = (now ?? DateTime.now()).toUtc().add(_baghdad);
    return DateTime(local.year, local.month, local.day);
  }

  static DateTime plusDays(DateTime day, int days) =>
      DateTime(day.year, day.month, day.day + days);

  /// Same decision the store makes, on the stored moments themselves.
  static BannerState stateOf(Map<String, dynamic> row, [DateTime? now]) {
    if (row['active'] != true || '${row['status']}' != 'active') {
      return BannerState.off;
    }
    final at = (now ?? DateTime.now()).toUtc();
    final ends = DateTime.tryParse('${row['ends_at'] ?? ''}')?.toUtc();
    final starts = DateTime.tryParse('${row['starts_at'] ?? ''}')?.toUtc();
    if (ends != null && ends.isBefore(at)) return BannerState.ended;
    if (starts != null && starts.isAfter(at)) return BannerState.scheduled;
    return BannerState.showing;
  }

  /// True when switching the banner on would not make it appear.
  static bool isPast(Map<String, dynamic> row, [DateTime? now]) {
    final ends = DateTime.tryParse('${row['ends_at'] ?? ''}')?.toUtc();
    return ends != null && ends.isBefore((now ?? DateTime.now()).toUtc());
  }

  Map<String, dynamic> toRow() => {
        'starts_at': start == null
            ? null
            : DateTime.utc(start!.year, start!.month, start!.day)
                .subtract(_baghdad)
                .toIso8601String(),
        'ends_at': end == null
            ? null
            : DateTime.utc(end!.year, end!.month, end!.day, 23, 59, 59)
                .subtract(_baghdad)
                .toIso8601String(),
      };

  /// An error the admin can act on, or null when the days make sense.
  String? problem([DateTime? now]) {
    if (end == null) return null;
    if (start != null && end!.isBefore(start!)) {
      return 'تاريخ الانتهاء قبل تاريخ البدء';
    }
    if (end!.isBefore(today(now))) {
      return 'تاريخ الانتهاء فات، الإعلان ما راح يطلع بالمتجر';
    }
    return null;
  }

  static String label(DateTime day) => '${day.year}/${day.month}/${day.day}';

  String get range {
    if (start == null && end == null) return 'بدون تاريخ، يبقى طالع';
    if (end == null) return 'من ${label(start!)}، بدون انتهاء';
    if (start == null) return 'لحد ${label(end!)}';
    return 'من ${label(start!)} لحد ${label(end!)}';
  }
}
