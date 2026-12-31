import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/category_icon_key.dart';

/// One section of the store as it appears in the round-cornered icon row.
class CategoryIconItem {
  final String id;
  final String type;
  final String name;
  final bool active;

  const CategoryIconItem({
    required this.id,
    required this.type,
    required this.name,
    this.active = true,
  });

  static const dealsItem =
      CategoryIconItem(id: '__deals__', type: 'deal', name: 'عروض');

  String get key => CategoryIconKey.of(id: id, type: type, name: name);

  IconData get symbol {
    if (key == CategoryIconKey.deals) return Icons.local_offer_rounded;
    if (type.startsWith('booklet')) return Icons.menu_book_rounded;
    if (type.startsWith('gift')) return Icons.card_giftcard_rounded;
    if (name.contains('كتب')) return Icons.auto_stories_rounded;
    return Icons.edit_rounded;
  }

  /// Same soft tile colours the store puts behind the picture.
  Color get tile {
    if (key == CategoryIconKey.deals) return const Color(0xFFFFF2DC);
    if (type.startsWith('booklet')) return const Color(0xFFE7EFFD);
    if (type.startsWith('gift')) return const Color(0xFFFDE8EA);
    if (name.contains('كتب')) return const Color(0xFFE1F6F9);
    return const Color(0xFFFFF2DC);
  }
}

/// The tile exactly as the student sees it.
class CategoryIconTile extends StatelessWidget {
  final CategoryIconItem item;
  final String imageUrl;
  final Uint8List? picked;
  final double size;

  const CategoryIconTile({
    super.key,
    required this.item,
    required this.imageUrl,
    this.picked,
    this.size = 64,
  });

  @override
  Widget build(BuildContext context) {
    final symbol = Center(
      child: Icon(item.symbol, size: size * .5, color: const Color(0xFF0B3FAF)),
    );
    final Widget child = picked != null
        ? Image.memory(picked!, fit: BoxFit.contain)
        : imageUrl.isEmpty
            ? symbol
            : Image.network(
                imageUrl,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => symbol,
              );
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * .09),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: item.tile,
        borderRadius: BorderRadius.circular(size * .31),
      ),
      child: child,
    );
  }
}

/// "Section icons" card: every icon in store order, tap one to change it.
class CategoryIconsCard extends StatelessWidget {
  final List<CategoryIconItem> items;
  final String Function(CategoryIconItem item) imageUrl;
  final ValueChanged<CategoryIconItem> onEdit;
  final Color accent;

  const CategoryIconsCard({
    super.key,
    required this.items,
    required this.imageUrl,
    required this.onEdit,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'أيقونات الأقسام بالمتجر',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
            ),
            const SizedBox(height: 2),
            Text(
              'اضغط على الأيقونة حتى تبدّل صورتها',
              style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 12,
              children: [for (final item in items) _tile(item)],
            ),
          ],
        ),
      ),
    );
  }

  Widget _tile(CategoryIconItem item) {
    return Semantics(
      button: true,
      label: 'تبديل أيقونة ${item.name}',
      child: InkWell(
        key: ValueKey('category-icon-${item.id}'),
        borderRadius: BorderRadius.circular(22),
        onTap: () => onEdit(item),
        child: SizedBox(
          width: 74,
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Opacity(
                    opacity: item.active ? 1 : .45,
                    child: CategoryIconTile(
                      item: item,
                      imageUrl: imageUrl(item),
                      size: 66,
                    ),
                  ),
                  PositionedDirectional(
                    end: -5,
                    bottom: -5,
                    child: Container(
                      width: 27,
                      height: 27,
                      decoration: BoxDecoration(
                        color: accent,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: const Icon(
                        Icons.photo_camera_rounded,
                        size: 14,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              Text(
                item.active ? item.name : '${item.name} (مخفي)',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shows the current picture, lets the admin pick another and see it in the
/// store tile before saving. Both callbacks return null or an error text.
class CategoryIconDialog extends StatefulWidget {
  final CategoryIconItem item;
  final String imageUrl;
  final Future<Uint8List?> Function() onPick;
  final Future<String?> Function() onSave;
  final Future<String?> Function() onClear;

  const CategoryIconDialog({
    super.key,
    required this.item,
    required this.imageUrl,
    required this.onPick,
    required this.onSave,
    required this.onClear,
  });

  @override
  State<CategoryIconDialog> createState() => _CategoryIconDialogState();
}

class _CategoryIconDialogState extends State<CategoryIconDialog> {
  Uint8List? picked;
  bool busy = false;
  String? error;

  Future<void> _pick() async {
    try {
      final bytes = await widget.onPick();
      if (!mounted || bytes == null) return;
      setState(() {
        picked = bytes;
        error = null;
      });
    } catch (e) {
      if (mounted) setState(() => error = '$e'.replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _run(Future<String?> Function() action) async {
    setState(() {
      busy = true;
      error = null;
    });
    // Let the progress ring paint: preparing the picture blocks the web page.
    await Future<void>.delayed(const Duration(milliseconds: 60));
    final message = await action();
    if (!mounted) return;
    if (message == null) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      busy = false;
      error = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !busy,
      child: AlertDialog(
        title: Text('أيقونة ${widget.item.name}'),
        content: SizedBox(
          width: 380,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: CategoryIconTile(
                    item: widget.item,
                    imageUrl: widget.imageUrl,
                    picked: picked,
                    size: 150,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  picked == null
                      ? 'هيج تطلع هسه بالمتجر'
                      : 'هيج راح تطلع بالمتجر بعد الحفظ',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 14),
                FilledButton.tonalIcon(
                  onPressed: busy ? null : _pick,
                  icon: const Icon(Icons.photo_library_rounded),
                  label: Text(picked == null ? 'اختيار صورة' : 'اختيار صورة ثانية'),
                ),
                if (picked == null && widget.imageUrl.isNotEmpty)
                  TextButton.icon(
                    onPressed: busy ? null : () => _run(widget.onClear),
                    icon: const Icon(Icons.restore_rounded),
                    label: const Text('حذف الصورة والرجوع للرسمة الأصلية'),
                  ),
                const SizedBox(height: 6),
                Text(
                  'الأفضل صورة مربعة وبدون خلفية، أقل من 5 ميكا.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade700, fontSize: 12.5),
                ),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFFB42318),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: busy ? null : () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: busy || picked == null ? null : () => _run(widget.onSave),
            child: busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  )
                : const Text('حفظ'),
          ),
        ],
      ),
    );
  }
}
