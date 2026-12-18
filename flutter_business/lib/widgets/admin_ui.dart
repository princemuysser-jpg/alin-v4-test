import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/business_format.dart';
import 'business_brand.dart';

/// Shared pieces for the manager's finance, store and accounts sections.
class AdminUi {
  static const tealText = Color(0xFF0B625E);
  static const redText = Color(0xFF9E2731);
  static const blue = Color(0xFF3F78C9);
  static const amber = Color(0xFFC9820F);

  static Widget page({
    required bool wide,
    required List<Widget> children,
  }) => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    padding: EdgeInsets.fromLTRB(wide ? 28 : 14, 18, wide ? 28 : 14, 32),
    children: children,
  );

  static Widget header({
    required String title,
    required String subtitle,
    required bool wide,
    List<Widget> actions = const [],
  }) {
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: wide ? 28 : 23,
            height: 1.35,
            fontWeight: FontWeight.w800,
            color: BusinessBrand.ink,
          ),
        ),
        Text(
          subtitle,
          style: const TextStyle(fontSize: 14, color: BusinessBrand.muted),
        ),
      ],
    );
    if (actions.isEmpty) return text;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [text, Wrap(spacing: 8, runSpacing: 8, children: actions)],
    );
  }

  static Widget panel({required Widget child}) => Material(
    color: BusinessBrand.runtimeCard,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: const BorderSide(color: BusinessBrand.border),
    ),
    clipBehavior: Clip.antiAlias,
    child: child,
  );

  static Widget panelTitle(String title, {String? hint, Widget? trailing}) =>
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(18, 10, 8, 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: BusinessBrand.ink,
                    ),
                  ),
                  if (hint != null)
                    Text(
                      hint,
                      style: const TextStyle(
                        fontSize: 13,
                        color: BusinessBrand.muted,
                      ),
                    ),
                ],
              ),
            ),
            if (trailing != null)
              Flexible(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: trailing,
                ),
              ),
          ],
        ),
      );

  /// An amount in dinars. Null means "not available", never zero.
  static Widget amount(
    num? value, {
    double size = 19,
    Color color = BusinessBrand.ink,
    AlignmentGeometry alignment = AlignmentDirectional.centerStart,
  }) {
    if (value == null) {
      return const Text(
        'غير متوفر',
        style: TextStyle(fontSize: 14, color: BusinessBrand.muted),
      );
    }
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: Text.rich(
        TextSpan(
          text: BusinessFormat.grouped(value),
          children: [
            TextSpan(
              text: ' د.ع',
              style: TextStyle(
                fontSize: math.max(12, size * .5),
                fontWeight: FontWeight.w500,
                color: BusinessBrand.muted,
              ),
            ),
          ],
        ),
        maxLines: 1,
        style: TextStyle(
          fontSize: size,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }

  /// A figure with its label, used in the row of totals at the top.
  static Widget stat({
    required String label,
    required String hint,
    required Widget value,
    required Color accent,
    VoidCallback? onTap,
  }) => panel(
    child: InkWell(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          border: BorderDirectional(start: BorderSide(color: accent, width: 4)),
        ),
        padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: BusinessBrand.ink,
              ),
            ),
            const SizedBox(height: 6),
            value,
            const SizedBox(height: 2),
            Text(
              hint,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12.5, color: BusinessBrand.muted),
            ),
          ],
        ),
      ),
    ),
  );

  /// Lays stats out in one row when there is room, otherwise in a column.
  /// [compact] keeps short counts side by side on phones too.
  static Widget stats(
    List<Widget> items, {
    required bool wide,
    bool compact = false,
  }) {
    if (!wide && !compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            items[i],
          ],
        ],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) SizedBox(width: wide ? 14 : 8),
            Expanded(child: items[i]),
          ],
        ],
      ),
    );
  }

  static Widget pill(String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    decoration: BoxDecoration(
      color: BusinessBrand.pastel(color),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: Color.lerp(color, Colors.black, .35),
      ),
    ),
  );

  static Widget empty(String text, {IconData icon = Icons.check_circle_outline}) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
        child: Row(
          children: [
            Icon(icon, size: 20, color: BusinessBrand.muted),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(fontSize: 14, color: BusinessBrand.muted),
              ),
            ),
          ],
        ),
      );

  static Widget avatar(String name, Color color) {
    final trimmed = name.trim();
    return CircleAvatar(
      radius: 18,
      backgroundColor: BusinessBrand.pastel(color),
      child: Text(
        trimmed.isEmpty ? '؟' : trimmed.characters.first,
        style: TextStyle(
          fontWeight: FontWeight.w800,
          color: Color.lerp(color, Colors.black, .35),
        ),
      ),
    );
  }

  static String date(dynamic value) {
    final text = '${value ?? ''}';
    return text.length >= 10 ? text.substring(0, 10) : text;
  }
}
