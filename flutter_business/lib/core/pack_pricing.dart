import 'business_format.dart';

/// Explains a set price next to the single price, or null when incomplete.
String? packSummary({
  required num unitPrice,
  required int packSize,
  required num packPrice,
}) {
  if (unitPrice <= 0 || packSize < 2 || packPrice <= 0) return null;
  final each = (packPrice / packSize).round();
  final saved = unitPrice * packSize - packPrice;
  final head = 'القطعة بالسيت تطلع ${BusinessFormat.money(each)}';
  if (saved <= 0) return '$head. انتبه: السيت مو أرخص من المفرد';
  return '$head، والطالب يوفر ${BusinessFormat.money(saved)}';
}

/// Pieces to hand over for an order row, counting the pieces in each set.
num orderPieces(Map<String, dynamic> row) {
  final qty = num.tryParse('${row['qty'] ?? ''}') ?? 0;
  final pack = num.tryParse('${row['pack_size'] ?? ''}') ?? 0;
  return (qty <= 0 ? 1 : qty) * (pack >= 2 ? pack : 1);
}
