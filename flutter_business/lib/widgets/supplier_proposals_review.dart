import 'package:flutter/material.dart';

import '../core/business_format.dart';
import 'business_brand.dart';
import 'content_identity.dart';

/// New items suppliers want to sell, waiting for the manager.
class SupplierProposalsReview extends StatelessWidget {
  final List<Map<String, dynamic>> proposals;
  final String Function(dynamic path) imageUrl;
  final ValueChanged<Map<String, dynamic>> onApprove;
  final ValueChanged<Map<String, dynamic>> onReject;

  const SupplierProposalsReview({
    super.key,
    required this.proposals,
    required this.imageUrl,
    required this.onApprove,
    required this.onReject,
  });

  static num _n(dynamic v) => num.tryParse('${v ?? ''}') ?? 0;

  @override
  Widget build(BuildContext context) {
    final id = ContentIdentity.of(ContentSection.supplierHome);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
      decoration: BoxDecoration(
        color: id.soft,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: id.accent.withValues(alpha: .3)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.add_business_rounded, color: id.deep),
          const SizedBox(width: 8),
          Expanded(child: Text('مواد يقترحها الموردين (${proposals.length})',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: id.deep))),
        ]),
        const SizedBox(height: 10),
        LayoutBuilder(builder: (context, box) {
          final wide = box.maxWidth >= 760;
          final width = wide ? (box.maxWidth - 10) / 2 : box.maxWidth;
          return Wrap(spacing: 10, children: [
            for (final p in proposals) SizedBox(width: width, child: _card(p, id)),
          ]);
        }),
      ]),
    );
  }

  Widget _card(Map<String, dynamic> p, ContentIdentity id) {
    final images = p['images'] is List ? p['images'] as List : const [];
    final url = images.isEmpty ? '' : imageUrl(images.first);
    final description = '${p['description'] ?? ''}'.trim();
    final pack = _n(p['pack_size']);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 68, height: 68,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(color: id.soft, borderRadius: BorderRadius.circular(14)),
              child: url.isEmpty
                  ? Icon(Icons.inventory_2_rounded, color: id.accent, size: 30)
                  : Image.network(url, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Icon(Icons.inventory_2_rounded, color: id.accent)),
            ),
            const SizedBox(width: 11),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${p['name']}', maxLines: 2, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5)),
              Text('المورّد: ${p['supplier_name'] ?? ''}',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: id.deep)),
              Text('${BusinessFormat.money(_n(p['price']))} • عنده ${_n(p['stock']).round()} قطعة'
                  '${images.length > 1 ? ' • ${images.length} صور' : ''}',
                style: const TextStyle(fontSize: 13, color: BusinessBrand.muted)),
              if (pack >= 2)
                Text('السيت ${pack.round()} قطعة بـ${BusinessFormat.money(_n(p['pack_price']))}',
                  style: const TextStyle(fontSize: 13, color: BusinessBrand.muted)),
            ])),
          ]),
          if (description.isNotEmpty && description != 'null')
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(description, maxLines: 3, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, height: 1.5)),
            ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(flex: 3, child: FilledButton(
              onPressed: () => onApprove(p),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF1B7F4B), foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(44)),
              child: const FittedBox(child: Text('راجعها ووافق', maxLines: 1)),
            )),
            const SizedBox(width: 8),
            Expanded(flex: 2, child: OutlinedButton(
              onPressed: () => onReject(p),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFC43D45), minimumSize: const Size.fromHeight(44)),
              child: const Text('ارفض', maxLines: 1),
            )),
          ]),
        ]),
      ),
    );
  }
}

/// Asks why, because the supplier sees the reason. Null when dismissed.
Future<String?> askProposalRejection(BuildContext context, String name) async {
  final reason = TextEditingController();
  final result = await showDialog<String>(
    context: context,
    builder: (dc) => StatefulBuilder(builder: (dc, set) => AlertDialog(
      title: const Text('ليش ما تقبلها؟'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(name, style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        TextField(
          controller: reason,
          autofocus: true,
          maxLength: 300,
          maxLines: 2,
          onChanged: (_) => set(() {}),
          decoration: const InputDecoration(
            labelText: 'السبب (يشوفه المورّد)',
            hintText: 'مثلاً: السعر عالي',
          ),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dc), child: const Text('رجوع')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFFC43D45)),
          onPressed: reason.text.trim().isEmpty ? null : () => Navigator.pop(dc, reason.text.trim()),
          child: const Text('ارفضها'),
        ),
      ],
    )),
  );
  WidgetsBinding.instance.addPostFrameCallback((_) => reason.dispose());
  return result;
}
