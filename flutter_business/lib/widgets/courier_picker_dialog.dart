import 'package:flutter/material.dart';

import 'business_brand.dart';

class CourierChoice {
  final String id;
  final String name;
  final bool available;
  final bool coversArea;
  final int openOrders;
  final bool isCurrent;

  const CourierChoice({
    required this.id,
    required this.name,
    required this.available,
    required this.coversArea,
    required this.openOrders,
    required this.isCurrent,
  });
}

/// Pops with the chosen courier id. The best match is listed first.
class CourierPickerDialog extends StatefulWidget {
  final String title;
  final String subtitle;
  final List<CourierChoice> choices;

  /// The current courier refused this order, so he is listed last.
  final bool rejected;

  const CourierPickerDialog({
    super.key,
    required this.title,
    required this.subtitle,
    required this.choices,
    this.rejected = false,
  });

  static List<CourierChoice> ranked(
    List<CourierChoice> choices, {
    required bool rejected,
  }) {
    int score(CourierChoice c) =>
        (rejected && c.isCurrent ? 100000 : 0) +
        (c.coversArea ? 0 : 10000) +
        (c.available ? 0 : 1000) +
        c.openOrders;
    return [...choices]..sort((a, b) => score(a).compareTo(score(b)));
  }

  @override
  State<CourierPickerDialog> createState() => _CourierPickerDialogState();
}

class _CourierPickerDialogState extends State<CourierPickerDialog> {
  late final choices = CourierPickerDialog.ranked(
    widget.choices,
    rejected: widget.rejected,
  );
  late String? selected = widget.rejected
      ? null
      : choices.where((c) => c.isCurrent).map((c) => c.id).firstOrNull;

  String _detail(CourierChoice c) => [
    if (widget.rejected && c.isCurrent) 'رفض هذا الطلب',
    c.coversArea ? 'يغطي المنطقة' : 'المنطقة مو مسجلة عليه',
    if (!c.available) 'مو فارغ هسه',
    switch (c.openOrders) {
      0 => 'ما عنده طلبات',
      1 => 'عنده طلب واحد',
      2 => 'عنده طلبين',
      _ => 'عنده ${c.openOrders} طلبات',
    },
  ].join('، ');

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.title, style: const TextStyle(fontWeight: FontWeight.w800)),
        Text(
          widget.subtitle,
          style: const TextStyle(fontSize: 14, color: BusinessBrand.muted),
        ),
      ],
    ),
    content: SizedBox(
      width: 420,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [for (final choice in choices) _row(choice)],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('رجوع'),
      ),
      FilledButton(
        onPressed: selected == null
            ? null
            : () => Navigator.pop(context, selected),
        child: Text(widget.rejected ? 'حوّل الطلب' : 'عيّن'),
      ),
    ],
  );

  Widget _row(CourierChoice choice) {
    final active = choice.id == selected;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        selected: active,
        button: true,
        child: Material(
          color: BusinessBrand.runtimeCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(
              width: active ? 2 : 1,
              color: active ? BusinessBrand.runtimePrimary : BusinessBrand.border,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => setState(() => selected = choice.id),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
              child: Row(
                children: [
                  Icon(
                    active
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: active
                        ? BusinessBrand.runtimePrimary
                        : BusinessBrand.muted,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          choice.name,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: BusinessBrand.ink,
                          ),
                        ),
                        Text(
                          _detail(choice),
                          style: TextStyle(
                            fontSize: 13,
                            color: choice.coversArea
                                ? BusinessBrand.muted
                                : BusinessBrand.warning,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
