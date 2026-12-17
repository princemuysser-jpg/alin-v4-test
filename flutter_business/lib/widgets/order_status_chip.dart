import 'package:flutter/material.dart';

import 'business_brand.dart';

class OrderStatusChip extends StatelessWidget {
  final String status;
  final String label;

  const OrderStatusChip({super.key, required this.status, required this.label});

  static Color color(String status) => switch (status) {
    'new' || 'pending' || 'pending_admin' => const Color(0xFFC9820F),
    'ready' => BusinessBrand.teal,
    'cancelled' || 'canceled' || 'rejected' => BusinessBrand.danger,
    'completed' || 'delivered' || 'done' => const Color(0xFF8292A6),
    _ => const Color(0xFF3F78C9),
  };

  @override
  Widget build(BuildContext context) {
    final accent = color(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: BusinessBrand.pastel(accent, strength: .15),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: Color.lerp(accent, Colors.black, .42),
        ),
      ),
    );
  }
}
