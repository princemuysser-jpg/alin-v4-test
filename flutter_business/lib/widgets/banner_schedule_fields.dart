import 'package:flutter/material.dart';

import '../core/banner_schedule.dart';

/// Start and end day of a banner, with quick lengths under them.
class BannerScheduleFields extends StatelessWidget {
  final BannerSchedule value;
  final ValueChanged<BannerSchedule> onChanged;

  const BannerScheduleFields({
    super.key,
    required this.value,
    required this.onChanged,
  });

  static const _lengths = [
    (7, 'أسبوع'),
    (14, 'أسبوعين'),
    (30, 'شهر'),
  ];

  Future<DateTime?> _ask(
    BuildContext context,
    String help,
    DateTime initial,
    DateTime first,
  ) {
    final last = BannerSchedule.plusDays(BannerSchedule.today(), 730);
    return showDatePicker(
      context: context,
      helpText: help,
      firstDate: first,
      lastDate: last,
      initialDate: initial.isBefore(first)
          ? first
          : initial.isAfter(last)
              ? last
              : initial,
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = BannerSchedule.today();
    final start = value.start ?? today;
    final from = start.isBefore(today) ? today : start;
    final problem = value.problem();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _DayBox(
                key: const ValueKey('banner-start'),
                label: 'يبدي',
                text: value.start == null
                    ? 'من هسه'
                    : BannerSchedule.label(value.start!),
                onTap: () async {
                  final day = await _ask(
                    context,
                    'يمته يبدي الإعلان؟',
                    start,
                    start.isBefore(today) ? start : today,
                  );
                  if (day == null) return;
                  final end = value.end;
                  onChanged(BannerSchedule(
                    start: day,
                    end: end != null && end.isBefore(day) ? day : end,
                  ));
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _DayBox(
                key: const ValueKey('banner-end'),
                label: 'ينتهي',
                text: value.end == null
                    ? 'بدون انتهاء'
                    : BannerSchedule.label(value.end!),
                error: problem != null,
                onTap: () async {
                  final day = await _ask(
                    context,
                    'يمته ينتهي الإعلان؟',
                    value.end ?? BannerSchedule.plusDays(from, 6),
                    from,
                  );
                  if (day != null) {
                    onChanged(BannerSchedule(start: value.start, end: day));
                  }
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (days, name) in _lengths)
              ChoiceChip(
                label: Text(name),
                selected: value.end == BannerSchedule.plusDays(from, days - 1),
                onSelected: (_) => onChanged(BannerSchedule(
                  start: from,
                  end: BannerSchedule.plusDays(from, days - 1),
                )),
              ),
            ChoiceChip(
              label: const Text('بدون انتهاء'),
              selected: value.end == null,
              onSelected: (_) => onChanged(BannerSchedule(start: value.start)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          problem ??
              (start.isAfter(today)
                  ? 'يطلع بالمتجر وحده بيوم ${BannerSchedule.label(start)}'
                  : value.end == null
                      ? 'يطلع بالمتجر من هسه ويبقى لحد ما توقفه'
                      : 'يطلع بالمتجر من هسه ويختفي وحده بعد يوم ${BannerSchedule.label(value.end!)}'),
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: problem != null
                ? const Color(0xFFB42318)
                : const Color(0xFF475467),
          ),
        ),
      ],
    );
  }
}

class _DayBox extends StatelessWidget {
  final String label;
  final String text;
  final bool error;
  final VoidCallback onTap;

  const _DayBox({
    super.key,
    required this.label,
    required this.text,
    required this.onTap,
    this.error = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = error ? const Color(0xFFB42318) : const Color(0xFF6B3FD4);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .06),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: .35)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF475467),
                    ),
                  ),
                  Text(
                    text,
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                ],
              ),
            ),
            Icon(Icons.calendar_month_rounded, size: 20, color: color),
          ],
        ),
      ),
    );
  }
}

/// Asked when an ended banner is switched on again. Null means cancelled.
Future<BannerSchedule?> askBannerSchedule(BuildContext context) {
  final today = BannerSchedule.today();
  var value = BannerSchedule(
    start: today,
    end: BannerSchedule.plusDays(today, 6),
  );
  return showDialog<BannerSchedule>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setLocal) => AlertDialog(
        title: const Text('لحد يمته يبقى الإعلان؟'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: BannerScheduleFields(
              value: value,
              onChanged: (v) => setLocal(() => value = v),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: value.problem() != null
                ? null
                : () => Navigator.pop(dialogContext, value),
            child: const Text('شغّل الإعلان'),
          ),
        ],
      ),
    ),
  );
}
