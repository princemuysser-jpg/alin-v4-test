import 'package:flutter/material.dart';

import '../core/alin_order_slip.dart';
import 'business_brand.dart';

AlinSlipPaper? _lastPaper;

/// Asks for the paper size (remembered for next time) and prints the slip.
Future<void> printAlinOrderSlipFor(
  BuildContext context,
  Map<String, dynamic> order, {
  String? courierName,
}) async {
  final paper = await showModalBottomSheet<AlinSlipPaper>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('على شنو تطبع الوصل؟', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
              const SizedBox(height: 10),
              _option(sheet, AlinSlipPaper.roll80, Icons.receipt_long_rounded, 'طابعة الوصولات', 'ورق 80 ملم'),
              const SizedBox(height: 8),
              _option(sheet, AlinSlipPaper.a5, Icons.description_rounded, 'طابعة عادية', 'نص ورقة A4'),
            ],
          ),
        ),
      ),
    ),
  );
  if (paper == null || !context.mounted) return;
  _lastPaper = paper;
  try {
    await printAlinOrderSlip(AlinOrderSlip.fromOrder(order, courierName: courierName), paper);
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('تعذر طباعة الوصل: ${'$e'.replaceFirst('Exception: ', '')}')),
    );
  }
}

Widget _option(BuildContext sheet, AlinSlipPaper paper, IconData icon, String title, String hint) {
  final chosen = _lastPaper == paper;
  return Material(
    color: chosen ? BusinessBrand.softBlue : Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(color: chosen ? BusinessBrand.navy : const Color(0xFFDCE3EE)),
    ),
    child: ListTile(
      leading: Icon(icon, color: BusinessBrand.navy),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      subtitle: Text(chosen ? '$hint • آخر اختيار' : hint),
      onTap: () => Navigator.pop(sheet, paper),
    ),
  );
}
