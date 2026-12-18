import 'package:flutter/material.dart';
import '../core/alin_theme.dart';
import '../core/app_scope.dart';
import '../models/catalog.dart';
import '../screens/details_screen.dart';
import 'alin_icons.dart';
import 'alin_network_image.dart';

/// Product / booklet card from the new design: soft picture tile, orange
/// discount tag, heart, teacher or section, rating, price and a quick add button.
class ProductCard extends StatelessWidget {
  final StoreItem item;
  const ProductCard({super.key, required this.item});

  String _money(num value) {
    final digits = value.round().toString();
    return digits.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final favorite = c.isFavorite(item);
    final teacher = c.bootstrap?.teacherNames[item.teacherId] ?? '';
    final reviews = c.reviewsFor(item);
    final rating = c.averageRating(item);
    final soldOut = item.isProduct && item.stock <= 0;
    final tile = dark
        ? const Color(0xFF172742)
        : item.isBooklet
            ? AlinTheme.softBlue
            : AlinTheme.softOrange;
    final secondLine = item.isBooklet
        ? (teacher.isNotEmpty ? AlinIcons.teacherTitle(teacher) : item.subtitle)
        : (item.subtitle.isNotEmpty ? item.subtitle : 'منتج');

    void open() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DetailsScreen(item: item)));

    Future<void> quickAdd() async {
      if (item.hasVariants) return open();
      final messenger = ScaffoldMessenger.of(context);
      try {
        await c.addToCart(item);
        messenger.showSnackBar(const SnackBar(content: Text('تمت الإضافة إلى السلة')));
      } catch (e) {
        messenger.showSnackBar(SnackBar(content: Text('$e'.replaceFirst('Exception: ', ''))));
      }
    }

    return Material(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: open,
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Theme.of(context).dividerColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(color: tile, borderRadius: BorderRadius.circular(15)),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: AlinNetworkImage(path: item.imagePath, fit: BoxFit.contain, thumbnail: true),
                        ),
                      ),
                      if (item.hasDiscount)
                        PositionedDirectional(
                          top: 7,
                          start: 7,
                          child: _Tag(text: 'خصم ${item.discountPercent}%'),
                        ),
                      if (soldOut)
                        const PositionedDirectional(top: 7, start: 7, child: _Tag(text: 'نفد', grey: true)),
                      if (item.deliveryTime.isNotEmpty)
                        PositionedDirectional(
                          bottom: 6,
                          start: 6,
                          end: 6,
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                              decoration: BoxDecoration(
                                color: dark ? const Color(0xFF0B3A44) : Colors.white,
                                borderRadius: BorderRadius.circular(9),
                                border: Border.all(color: AlinTheme.cyan.withValues(alpha: .6)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.local_shipping_rounded, size: 13, color: Color(0xFF0B8597)),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      item.deliveryTime,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: dark ? const Color(0xFF9FE6F0) : const Color(0xFF0B6E7C)),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      PositionedDirectional(
                        top: 6,
                        end: 6,
                        child: Material(
                          color: Theme.of(context).colorScheme.surface,
                          borderRadius: BorderRadius.circular(10),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => c.toggleFavorite(item),
                            child: SizedBox(
                              width: 30,
                              height: 30,
                              child: Icon(
                                favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                size: 17,
                                color: AlinTheme.heart,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(5, 7, 5, 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, height: 1.35)),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            secondLine,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant),
                          ),
                        ),
                        if (reviews.isNotEmpty) ...[
                          const SizedBox(width: 4),
                          Text('★ ${rating.toStringAsFixed(1)}', style: const TextStyle(fontSize: 11, color: Color(0xFFE8A21A), fontWeight: FontWeight.w800)),
                        ],
                      ],
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text.rich(
                                TextSpan(children: [
                                  TextSpan(text: _money(item.price), style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.primary)),
                                  TextSpan(text: ' د.ع', style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                                ]),
                                maxLines: 1,
                              ),
                              if (item.hasDiscount)
                                Text(
                                  _money(item.oldPrice!),
                                  style: const TextStyle(fontSize: 10.5, color: Color(0xFF9AA8BD), decoration: TextDecoration.lineThrough),
                                ),
                            ],
                          ),
                        ),
                        Material(
                          color: soldOut ? Theme.of(context).dividerColor : Theme.of(context).colorScheme.primary,
                          borderRadius: BorderRadius.circular(11),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(11),
                            onTap: soldOut ? null : quickAdd,
                            child: SizedBox(
                              width: 32,
                              height: 32,
                              child: Center(child: AlinSvg(AlinIcons.plus(soldOut ? '#8494AD' : (Theme.of(context).brightness == Brightness.dark ? '#04173D' : '#FFFFFF')), size: 20)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  final String text;
  final bool grey;
  const _Tag({required this.text, this.grey = false});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: grey ? const Color(0xFF5B6B85) : AlinTheme.orange,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          text,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: grey ? Colors.white : AlinTheme.onOrange),
        ),
      );
}
