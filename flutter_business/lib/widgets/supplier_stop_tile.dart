import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/supplier_stops.dart';
import 'business_brand.dart';

/// Supplier name, address, phone and readiness, on courier and manager orders.
class SupplierStopTile extends StatelessWidget {
  final SupplierStop stop;

  /// The manager calls the student when something is missing.
  final bool forManager;

  const SupplierStopTile({super.key, required this.stop, this.forManager = false});

  @override
  Widget build(BuildContext context) {
    final color = stop.unavailable.isNotEmpty || stop.reopenOn != null
        ? const Color(0xFFC43D45)
        : stop.allReady
        ? const Color(0xFF1B7F4B)
        : const Color(0xFF9A6700);
    final label = forManager && stop.skip ? 'المادة ما موجودة عنده' : stop.stateLabel;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 5),
      padding: const EdgeInsetsDirectional.fromSTEB(12, 9, 6, 9),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: .28)),
      ),
      child: Row(children: [
        Icon(Icons.storefront_rounded, color: color, size: 22),
        const SizedBox(width: 9),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(forManager ? 'المورّد: ${stop.name}' : 'تستلمه من: ${stop.name}',
            maxLines: 2, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w800, color: BusinessBrand.ink)),
          if (stop.address.isNotEmpty)
            Text(stop.address, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, color: BusinessBrand.ink)),
          Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: color)),
          if (stop.unavailable.isNotEmpty)
            Text('ما موجود: ${stop.unavailable.join('، ')}'
                '${stop.note.isEmpty ? '' : ' (${stop.note})'}',
              style: const TextStyle(fontSize: 13, color: BusinessBrand.ink)),
          if (forManager && stop.unavailable.isNotEmpty)
            const Text('اتصل بالطالب قبل ما يتحرك المندوب',
              style: TextStyle(fontSize: 13, color: BusinessBrand.muted)),
        ])),
        if (RegExp(r'\d').hasMatch(stop.phone))
          IconButton(
            tooltip: 'اتصل بالمورّد',
            color: color,
            onPressed: () => launchUrl(Uri.parse(
              'tel:${stop.phone.replaceAll(RegExp('[^0-9+]'), '')}')),
            icon: const Icon(Icons.call_rounded),
          ),
      ]),
    );
  }
}
