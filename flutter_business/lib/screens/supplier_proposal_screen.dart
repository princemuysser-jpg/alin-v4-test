import 'package:flutter/material.dart';

import '../core/pack_pricing.dart';
import '../data/business_repository.dart';
import '../data/business_supplier_repository.dart';
import '../data/store_image_uploader.dart';
import '../widgets/business_brand.dart';
import '../widgets/content_identity.dart';

/// A supplier describes an item he has; the manager decides if it is sold.
class SupplierProposalScreen extends StatefulWidget {
  final BusinessRepository repository;
  final String supplierId;

  const SupplierProposalScreen({
    super.key,
    required this.repository,
    required this.supplierId,
  });

  @override
  State<SupplierProposalScreen> createState() => _SupplierProposalScreenState();
}

class _SupplierProposalScreenState extends State<SupplierProposalScreen> {
  static const maxImages = 5;
  final name = TextEditingController();
  final price = TextEditingController();
  final stock = TextEditingController();
  final packSize = TextEditingController();
  final packPrice = TextEditingController();
  final description = TextEditingController();
  final images = <String>[];
  String type = 'stationery';
  bool sellsPack = false;
  bool uploading = false;
  bool sending = false;

  static num _n(String v) => num.tryParse(v.trim()) ?? 0;

  @override
  void dispose() {
    for (final c in [name, price, stock, packSize, packPrice, description]) {
      c.dispose();
    }
    super.dispose();
  }

  void _say(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> addImages() async {
    setState(() => uploading = true);
    try {
      final paths = await StoreImageUploader.pickMany(widget.repository.client,
        'supplier-proposals/${widget.supplierId}', maxImages - images.length);
      if (mounted) setState(() => images.addAll(paths));
    } catch (e) {
      if (mounted) _say(supplierErrorText(e));
    } finally {
      if (mounted) setState(() => uploading = false);
    }
  }

  Future<void> send() async {
    if (name.text.trim().length < 2) return _say('اكتب اسم المادة');
    if (_n(price.text) <= 0) return _say('اكتب سعر القطعة');
    if (_n(stock.text) <= 0) return _say('اكتب شكد قطعة عندك');
    if (sellsPack && (_n(packSize.text) < 2 || _n(packPrice.text) <= 0)) {
      return _say('اكتب عدد القطع بالسيت وسعره');
    }
    setState(() => sending = true);
    try {
      await widget.repository.supplierSubmitProposal({
        'name': name.text.trim(),
        'type': type,
        'price': _n(price.text),
        'stock': _n(stock.text),
        if (sellsPack) 'pack_size': _n(packSize.text).round(),
        if (sellsPack) 'pack_price': _n(packPrice.text),
        'description': description.text.trim(),
        'images': images,
      });
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => sending = false);
      _say(supplierErrorText(e));
    }
  }

  Widget _number(TextEditingController c, String label, {String? suffix, String? helper}) => TextField(
    controller: c,
    keyboardType: TextInputType.number,
    onChanged: (_) => setState(() {}),
    decoration: InputDecoration(labelText: label, suffixText: suffix, helperText: helper),
  );

  @override
  Widget build(BuildContext context) {
    final id = ContentIdentity.of(ContentSection.supplierProducts);
    final hint = !sellsPack ? null : packSummary(
      unitPrice: _n(price.text), packSize: _n(packSize.text).round(), packPrice: _n(packPrice.text));
    return Theme(
      data: id.theme(Theme.of(context)),
      child: Scaffold(
        appBar: AppBar(title: const Text('اقترح مادة جديدة')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Center(child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: id.soft, borderRadius: BorderRadius.circular(16)),
                child: Row(children: [
                  Icon(Icons.info_outline_rounded, color: id.deep),
                  const SizedBox(width: 10),
                  Expanded(child: Text(
                    'اكتب المادة وتوصل للإدارة. من توافق عليها تطلع بالمتجر ويوصلك إشعار.',
                    style: TextStyle(color: id.deep, height: 1.6, fontWeight: FontWeight.w700))),
                ]),
              ),
              const SizedBox(height: 14),
              Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Wrap(spacing: 10, runSpacing: 10, children: [
                    for (final path in images)
                      Stack(clipBehavior: Clip.none, children: [
                        Container(
                          width: 86, height: 86,
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(color: id.soft, borderRadius: BorderRadius.circular(14)),
                          child: Image.network(
                            StoreImageUploader.publicUrl(widget.repository.client, path, thumb: true),
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Icon(Icons.image_rounded, color: id.accent)),
                        ),
                        PositionedDirectional(top: -10, end: -10, child: IconButton(
                          tooltip: 'شيل الصورة',
                          onPressed: () => setState(() => images.remove(path)),
                          icon: const CircleAvatar(radius: 12, backgroundColor: Color(0xFFC43D45),
                            child: Icon(Icons.close_rounded, size: 15, color: Colors.white)),
                        )),
                      ]),
                    if (images.length < maxImages)
                      InkWell(
                        onTap: uploading ? null : addImages,
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          width: images.isEmpty ? 150 : 86, height: 86,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: id.accent, width: 1.5),
                          ),
                          child: Center(child: uploading
                              ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5))
                              : Column(mainAxisSize: MainAxisSize.min, children: [
                                  Icon(Icons.add_a_photo_rounded, color: id.accent),
                                  const SizedBox(height: 4),
                                  Text(images.isEmpty ? 'ضيف صور المادة' : 'بعد',
                                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: id.deep)),
                                ])),
                        ),
                      ),
                  ]),
                  const SizedBox(height: 6),
                  const Text('لحد 5 صور. الأولى هي الرئيسية.',
                    style: TextStyle(fontSize: 12.5, color: BusinessBrand.muted)),
                  const SizedBox(height: 14),
                  TextField(controller: name, maxLength: 120, decoration: const InputDecoration(
                    labelText: 'اسم المادة *', hintText: 'دفتر سلك 100 ورقة', counterText: '')),
                  const SizedBox(height: 12),
                  Row(children: [
                    for (final (value, label, icon) in const [
                      ('stationery', 'قرطاسية', Icons.edit_note_rounded),
                      ('gift', 'هدايا', Icons.card_giftcard_rounded),
                    ]) ...[
                      Expanded(child: InkWell(
                        onTap: () => setState(() => type = value),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          height: 48,
                          decoration: BoxDecoration(
                            color: type == value ? id.accent : Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: id.accent),
                          ),
                          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Icon(icon, size: 20, color: type == value ? Colors.white : id.deep),
                            const SizedBox(width: 7),
                            Text(label, style: TextStyle(fontWeight: FontWeight.w800,
                              color: type == value ? Colors.white : id.deep)),
                          ]),
                        ),
                      )),
                      if (value == 'stationery') const SizedBox(width: 10),
                    ],
                  ]),
                  const SizedBox(height: 14),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: _number(price, 'سعر البيع للقطعة *', suffix: 'د.ع')),
                    const SizedBox(width: 10),
                    Expanded(child: _number(stock, 'شكد قطعة عندك *')),
                  ]),
                  const SizedBox(height: 6),
                  const Text('هذا السعر اللي يدفعه الطالب. الإدارة تتفق وياك على نسبتك.',
                    style: TextStyle(fontSize: 12.5, color: BusinessBrand.muted)),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: sellsPack,
                    onChanged: (v) => setState(() => sellsPack = v),
                    title: const Text('ينباع بالسيت هم', style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                  if (sellsPack) ...[
                    Row(children: [
                      Expanded(child: _number(packSize, 'كم قطعة بالسيت *')),
                      const SizedBox(width: 10),
                      Expanded(child: _number(packPrice, 'سعر السيت *', suffix: 'د.ع')),
                    ]),
                    if (hint != null) Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(hint, style: TextStyle(fontSize: 13, height: 1.5,
                        fontWeight: FontWeight.w700, color: id.deep)),
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextField(controller: description, minLines: 2, maxLines: 4, maxLength: 1000,
                    decoration: const InputDecoration(labelText: 'وصف قصير (اختياري)',
                      hintText: 'القياس، الألوان، النوعية', counterText: '')),
                ],
              ))),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: uploading || sending ? null : send,
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                icon: sending
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
                    : const Icon(Icons.send_rounded),
                label: Text(sending ? 'جارٍ الإرسال' : 'دزها للإدارة'),
              ),
              const SizedBox(height: 24),
            ]),
          )),
        ]),
      ),
    );
  }
}
