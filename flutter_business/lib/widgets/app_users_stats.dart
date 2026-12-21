import 'package:flutter/material.dart';

import '../data/business_repository.dart';
import 'admin_ui.dart';
import 'business_brand.dart';

/// Phones that have the store app with notifications on.
class AppUsersStats {
  final int total;
  final int android;
  final int ios;
  final int active7d;
  final int new7d;
  final List<AppUsersDay> days;
  const AppUsersStats({
    required this.total,
    required this.android,
    required this.ios,
    required this.active7d,
    required this.new7d,
    required this.days,
  });

  static int _int(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

  factory AppUsersStats.fromJson(Map<String, dynamic> json) => AppUsersStats(
    total: _int(json['total']),
    android: _int(json['android']),
    ios: _int(json['ios']),
    active7d: _int(json['active_7d']),
    new7d: _int(json['new_7d']),
    days: [
      for (final d in (json['days'] is List ? json['days'] as List : const []))
        if (d is Map)
          AppUsersDay(
            day: DateTime.tryParse('${d['day']}') ?? DateTime(2000),
            added: _int(d['new']),
            total: _int(d['total']),
          ),
    ],
  );
}

class AppUsersDay {
  final DateTime day;
  final int added;
  final int total;
  const AppUsersDay({required this.day, required this.added, required this.total});
}

String groupedCount(int value) {
  final s = value.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return value < 0 ? '-$b' : b.toString();
}

const _missingNote = 'شغّل ملف قاعدة البيانات 031 حتى تطلع أرقام مستخدمين التطبيق.';

/// Loads the numbers and hands them to [builder]. Reloads when [refresh]
/// changes, keeping the last numbers on screen meanwhile.
class _AppUsersLoader extends StatefulWidget {
  final BusinessRepository repository;
  final int days;
  final int refresh;
  final Widget Function(AppUsersStats stats) builder;
  const _AppUsersLoader({
    required this.repository,
    required this.days,
    required this.builder,
    this.refresh = 0,
  });

  @override
  State<_AppUsersLoader> createState() => _AppUsersLoaderState();
}

class _AppUsersLoaderState extends State<_AppUsersLoader> {
  AppUsersStats? stats;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _AppUsersLoader old) {
    super.didUpdateWidget(old);
    if (old.refresh != widget.refresh) _load();
  }

  Future<void> _load() async {
    try {
      final raw = await widget.repository.adminAppStats(days: widget.days);
      if (!mounted) return;
      setState(() {
        stats = AppUsersStats.fromJson(raw);
        failed = false;
      });
    } catch (_) {
      if (mounted && stats == null) setState(() => failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = stats;
    if (current != null) return widget.builder(current);
    if (!failed) return const SizedBox(height: 4);
    return AdminUi.panel(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          const Icon(Icons.info_outline_rounded, color: BusinessBrand.muted),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(_missingNote, style: TextStyle(color: BusinessBrand.muted, fontSize: 13)),
          ),
          TextButton(
            onPressed: () {
              setState(() => failed = false);
              _load();
            },
            child: const Text('إعادة'),
          ),
        ]),
      ),
    );
  }
}

/// Home: a small card with how many phones have the app.
class AppUsersCard extends StatelessWidget {
  final BusinessRepository repository;
  final int refresh;
  const AppUsersCard({super.key, required this.repository, this.refresh = 0});

  @override
  Widget build(BuildContext context) => _AppUsersLoader(
    repository: repository,
    days: 7,
    refresh: refresh,
    builder: (s) => AdminUi.panel(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              const Icon(Icons.phone_iphone_rounded, color: BusinessBrand.navy),
              const SizedBox(width: 6),
              const Expanded(
                child: Text('مستخدمين التطبيق', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
              ),
              Text(
                '${groupedCount(s.total)} موبايل',
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: BusinessBrand.navy),
              ),
            ]),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              _chip('أندرويد', s.android, Icons.android_rounded),
              _chip('آيفون', s.ios, Icons.apple_rounded),
              _chip('فتحوه بآخر 7 أيام', s.active7d, Icons.bolt_rounded),
              _chip('جدد هالأسبوع', s.new7d, Icons.trending_up_rounded),
            ]),
            const SizedBox(height: 8),
            const Text(
              'ينحسب الموبايل المنصّب بيه التطبيق والمفعّل بيه الإشعارات.',
              style: TextStyle(color: BusinessBrand.muted, fontSize: 11.5),
            ),
          ],
        ),
      ),
    ),
  );

  static Widget _chip(String label, int value, IconData icon) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(color: BusinessBrand.softBlue, borderRadius: BorderRadius.circular(12)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 16, color: BusinessBrand.navy),
      const SizedBox(width: 5),
      Text('$label: ', style: const TextStyle(fontSize: 12.5, color: BusinessBrand.muted)),
      Text(groupedCount(value), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900)),
    ]),
  );
}

/// Reports: new phones per day for the last 30 days, with the running total.
class AppUsersChart extends StatelessWidget {
  final BusinessRepository repository;
  const AppUsersChart({super.key, required this.repository});

  static const _months = [
    'ك٢', 'شباط', 'آذار', 'نيسان', 'أيار', 'حزيران', 'تموز', 'آب', 'أيلول', 'ت١', 'ت٢', 'ك١',
  ];

  static String _label(DateTime d) => '${d.day} ${_months[d.month - 1]}';

  @override
  Widget build(BuildContext context) => _AppUsersLoader(
    repository: repository,
    days: 30,
    builder: (s) {
      final days = s.days;
      final peak = days.fold<int>(0, (m, d) => d.added > m ? d.added : m);
      final first = days.isEmpty ? 0 : days.first.total - days.first.added;
      final growth = s.total - first;
      return AdminUi.panel(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AdminUi.panelTitle(
                'مستخدمين التطبيق',
                hint: 'موبايلات جديدة كل يوم بآخر 30 يوم',
              ),
              const SizedBox(height: 6),
              Text(
                'هسه ${groupedCount(s.total)} موبايل — زادوا ${groupedCount(growth)} بآخر 30 يوم',
                style: const TextStyle(fontWeight: FontWeight.w800, color: BusinessBrand.navy),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 120,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final d in days)
                      Expanded(
                        child: Tooltip(
                          message: '${_label(d.day)}: ${d.added} جديد، المجموع ${groupedCount(d.total)}',
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 1.2),
                            child: Container(
                              height: peak == 0 ? 2 : 4 + 112 * d.added / peak,
                              decoration: BoxDecoration(
                                color: d.added == 0 ? const Color(0xFFDCE4F2) : BusinessBrand.navy,
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (days.isNotEmpty) ...[
                const SizedBox(height: 6),
                Row(children: [
                  Text(_label(days.first.day), style: const TextStyle(fontSize: 11, color: BusinessBrand.muted)),
                  const Spacer(),
                  Text(_label(days.last.day), style: const TextStyle(fontSize: 11, color: BusinessBrand.muted)),
                ]),
              ],
              const SizedBox(height: 4),
              Text(
                peak == 0 ? 'ماكو موبايلات جديدة بهالفترة.' : 'أعلى يوم: $peak موبايل جديد.',
                style: const TextStyle(fontSize: 12, color: BusinessBrand.muted),
              ),
            ],
          ),
        ),
      );
    },
  );
}
