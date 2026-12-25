import '../core/alin_config.dart';

num _num(dynamic value) => value is num ? value : num.tryParse('${value ?? 0}') ?? 0;
String _str(dynamic value) => '${value ?? ''}'.trim();

/// 5500 -> 5,500 (whole dinars; fractions are kept when present).
String groupedNumber(num value) {
  final whole = value.truncate().abs().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
  final fraction = value % 1 == 0 ? '' : value.abs().toStringAsFixed(2).split('.').last;
  return '${value < 0 ? '-' : ''}$whole${fraction.isEmpty ? '' : '.$fraction'}';
}
bool _bool(dynamic value) => value == true || value == 1 || _str(value).toLowerCase() == 'true';

class CategoryModel {
  final String id;
  final String name;
  final String type;
  final int sortOrder;
  CategoryModel({required this.id, required this.name, required this.type, required this.sortOrder});
  factory CategoryModel.fromMap(Map<String, dynamic> map) => CategoryModel(
        id: _str(map['id']),
        name: _str(map['name']),
        type: _str(map['type']),
        sortOrder: _num(map['sort_order']).toInt(),
      );
}

class SubcategoryModel {
  final String id;
  final String name;
  final String parentCategoryId;
  final int sortOrder;
  SubcategoryModel({required this.id, required this.name, required this.parentCategoryId, required this.sortOrder});
  factory SubcategoryModel.fromMap(Map<String, dynamic> map) => SubcategoryModel(
        id: _str(map['id']),
        name: _str(map['name']),
        parentCategoryId: _str(map['parent_category_id']),
        sortOrder: _num(map['sort_order']).toInt(),
      );
}

class VariantModel {
  final String id;
  final String productId;
  final String name;
  final String code;
  final String imagePath;
  final int stock;
  final int sortOrder;
  VariantModel({
    required this.id,
    required this.productId,
    required this.name,
    required this.code,
    required this.imagePath,
    required this.stock,
    required this.sortOrder,
  });
  factory VariantModel.fromMap(Map<String, dynamic> map) => VariantModel(
        id: _str(map['id']),
        productId: _str(map['product_id']),
        name: _str(map['name']),
        code: _str(map['code']),
        imagePath: _str(map['image_path']),
        stock: _num(map['stock']).toInt(),
        sortOrder: _num(map['sort_order']).toInt(),
      );
}

class StoreItem {
  final String id;
  final String kind;
  final String reviewKind;
  final String title;
  final String subtitle;
  final String description;
  final String subject;
  final String grade;
  final String category;
  final String categoryId;
  final String subcategoryId;
  final String imagePath;
  final List<String> images;
  final num price;
  final num? oldPrice;
  final num? packPrice;
  final int packSize;
  final int stock;
  final String teacherId;
  final num librarySharePercent;
  final List<VariantModel> variants;

  /// Typed by the admin, e.g. «خلال 24 ساعة». Empty when not set.
  final String deliveryTime;

  const StoreItem({
    required this.id,
    required this.kind,
    required this.reviewKind,
    required this.title,
    required this.subtitle,
    required this.description,
    required this.subject,
    required this.grade,
    required this.category,
    required this.categoryId,
    required this.subcategoryId,
    required this.imagePath,
    required this.images,
    required this.price,
    required this.oldPrice,
    required this.packPrice,
    required this.packSize,
    required this.stock,
    required this.teacherId,
    required this.librarySharePercent,
    required this.variants,
    this.deliveryTime = '',
  });

  factory StoreItem.product(Map<String, dynamic> map, List<VariantModel> allVariants) {
    final unit = _num(map['unit_price']);
    final sale = _num(map['sale_price']);
    final base = _num(map['price']);
    final normal = unit > 0 ? unit : (base > 0 ? base : sale);
    final current = sale > 0 && (normal <= 0 || sale <= normal) ? sale : normal;
    final comparison = base > 0 ? base : normal;
    final imageList = (map['images'] is List)
        ? (map['images'] as List).map(_str).where((e) => e.isNotEmpty).toList()
        : <String>[];
    final image = _str(map['image_path']);
    if (imageList.isEmpty && image.isNotEmpty) imageList.add(image);
    final id = _str(map['id']);
    final category = _str(map['category']).isNotEmpty ? _str(map['category']) : _str(map['type']);
    final subject = _str(map['subject']).isNotEmpty ? _str(map['subject']) : category;
    final type = _str(map['type']).isNotEmpty ? _str(map['type']) : 'product';
    return StoreItem(
      id: id,
      kind: 'product',
      reviewKind: type,
      title: _str(map['name']).isNotEmpty ? _str(map['name']) : _str(map['title']),
      subtitle: category,
      // Show both the short description and the longer details the admin wrote.
      description: {_str(map['description']).trim(), _str(map['details']).trim()}.where((e) => e.isNotEmpty).join('\n\n'),
      subject: subject,
      grade: _str(map['grade']),
      category: category,
      categoryId: _str(map['category_id']),
      subcategoryId: _str(map['subcategory_id']),
      imagePath: image,
      images: imageList,
      price: current,
      oldPrice: comparison > current && current > 0 ? comparison : null,
      packPrice: _num(map['pack_price']) > 0 ? _num(map['pack_price']) : null,
      packSize: _num(map['pack_size']).toInt(),
      stock: _num(map['stock']).toInt(),
      teacherId: _str(map['teacher_id']),
      librarySharePercent: 0,
      variants: allVariants.where((v) => v.productId == id).toList()..sort((a, b) => a.sortOrder.compareTo(b.sortOrder)),
      deliveryTime: _str(map['delivery_time']),
    );
  }

  factory StoreItem.booklet(Map<String, dynamic> map) {
    final current = _num(map['price']);
    final comparison = _num(map['original_price']);
    final subject = _str(map['subject']);
    final grade = _str(map['grade']);
    return StoreItem(
      id: _str(map['id']),
      kind: 'booklet',
      reviewKind: 'booklet',
      title: _str(map['title']),
      subtitle: [subject, grade, _str(map['year'])].where((e) => e.isNotEmpty).join(' • '),
      description: _str(map['description']),
      subject: subject,
      grade: grade,
      category: 'ملازم',
      categoryId: 'CAT-BOOKLETS',
      subcategoryId: '',
      imagePath: _str(map['cover_path']),
      images: _str(map['cover_path']).isEmpty ? const [] : [_str(map['cover_path'])],
      price: current,
      oldPrice: comparison > current && current > 0 ? comparison : null,
      packPrice: null,
      packSize: 0,
      stock: 999999,
      teacherId: _str(map['teacher_id']),
      librarySharePercent: _num(map['library_share_percent']),
      variants: const [],
      deliveryTime: _str(map['delivery_time']),
    );
  }

  bool get isBooklet => kind == 'booklet';
  bool get isProduct => !isBooklet;
  bool get isCourierOnlyBooklet => isBooklet && librarySharePercent <= 0;
  bool get hasPack => isProduct && packPrice != null && packSize > 1;
  bool get hasVariants => variants.isNotEmpty;
  bool get hasDiscount => oldPrice != null && oldPrice! > price && price > 0;

  int get discountPercent {
    if (!hasDiscount) return 0;
    final value = (((oldPrice! - price) / oldPrice!) * 100).round();
    if (value < 1) return 1;
    if (value > 99) return 99;
    return value;
  }

  num get savings => hasDiscount ? oldPrice! - price : 0;

  String get priceText => '${groupedNumber(price)} ${AlinConfig.currency}';
  String get oldPriceText => oldPrice == null
      ? ''
      : '${groupedNumber(oldPrice!)} ${AlinConfig.currency}';
}

class ProductReviewModel {
  final String id;
  final String kind;
  final String itemId;
  final int rating;
  final String comment;
  final DateTime? createdAt;

  const ProductReviewModel({
    required this.id,
    required this.kind,
    required this.itemId,
    required this.rating,
    required this.comment,
    required this.createdAt,
  });

  factory ProductReviewModel.fromMap(Map<String, dynamic> map) => ProductReviewModel(
        id: _str(map['id']),
        kind: _str(map['kind']),
        itemId: _str(map['item_id']),
        rating: _num(map['rating']).toInt().clamp(1, 5).toInt(),
        comment: _str(map['comment']),
        createdAt: DateTime.tryParse(_str(map['created_at'])),
      );
}

class BannerModel {
  final String id;
  final String title;
  final String subtitle;
  final String imagePath;
  final String linkUrl;
  final bool active;
  final DateTime? startsAt;
  final DateTime? endsAt;
  BannerModel({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.imagePath,
    required this.linkUrl,
    required this.active,
    required this.startsAt,
    required this.endsAt,
  });
  factory BannerModel.fromMap(Map<String, dynamic> map) => BannerModel(
        id: _str(map['id']),
        title: _str(map['title']),
        subtitle: _str(map['subtitle']),
        imagePath: _str(map['image_path']).isNotEmpty ? _str(map['image_path']) : _str(map['image_url']),
        linkUrl: _str(map['link_url']),
        active: map['active'] == null ? _str(map['status']) != 'inactive' : _bool(map['active']),
        startsAt: DateTime.tryParse(_str(map['starts_at'])),
        endsAt: DateTime.tryParse(_str(map['ends_at'])),
      );

  bool get isVisible {
    final now = DateTime.now().toUtc();
    if (!active) return false;
    if (startsAt != null && startsAt!.toUtc().isAfter(now)) return false;
    if (endsAt != null && endsAt!.toUtc().isBefore(now)) return false;
    return true;
  }
}

class NotificationModel {
  final String id;
  final String title;
  final String message;
  final DateTime? createdAt;
  NotificationModel({required this.id, required this.title, required this.message, required this.createdAt});
  factory NotificationModel.fromMap(Map<String, dynamic> map) => NotificationModel(
        id: _str(map['id']),
        title: _str(map['title']),
        message: _str(map['message']),
        createdAt: DateTime.tryParse(_str(map['created_at'])),
      );
}

class LibraryModel {
  final String id;
  final String name;
  final String area;
  final String landmark;
  final bool isOpen;
  LibraryModel({required this.id, required this.name, required this.area, required this.landmark, required this.isOpen});
  factory LibraryModel.fromMap(Map<String, dynamic> map) => LibraryModel(
        id: _str(map['id']),
        name: _str(map['name']),
        area: _str(map['area']),
        landmark: _str(map['landmark']),
        isOpen: _bool(map['is_open']) || _str(map['open_status']) == 'open',
      );
}

class DeliveryAreaModel {
  final String id;
  final String name;
  final num deliveryFee;
  DeliveryAreaModel({required this.id, required this.name, required this.deliveryFee});
  factory DeliveryAreaModel.fromMap(Map<String, dynamic> map) => DeliveryAreaModel(
        id: _str(map['id']),
        name: _str(map['name']),
        deliveryFee: _num(map['delivery_fee']),
      );
}

/// Most of one cart line the store can sell: its stock (counted in packs for
/// pack purchases) and never more than 50. Booklets have no stock limit.
int cartLineLimit(StoreItem item, String purchaseType, VariantModel? variant) {
  if (item.isBooklet) return 50;
  final units = variant != null ? variant.stock : item.stock;
  final perLine = purchaseType == 'pack' && item.packSize > 1 ? units ~/ item.packSize : units;
  if (perLine <= 0) return 0;
  return perLine > 50 ? 50 : perLine;
}

class CartItem {
  final StoreItem item;
  final int qty;
  final String purchaseType;
  final VariantModel? variant;

  const CartItem({required this.item, this.qty = 1, this.purchaseType = 'unit', this.variant});

  num get unitPrice => purchaseType == 'pack' && item.packPrice != null ? item.packPrice! : item.price;
  num get total => unitPrice * qty;

  CartItem copyWith({int? qty, String? purchaseType, VariantModel? variant, bool clearVariant = false}) => CartItem(
        item: item,
        qty: qty ?? this.qty,
        purchaseType: purchaseType ?? this.purchaseType,
        variant: clearVariant ? null : (variant ?? this.variant),
      );

  Map<String, dynamic> toLocalMap() => {
        'id': item.id,
        'kind': item.kind,
        'qty': qty,
        'purchase_type': purchaseType,
        'variant_id': variant?.id,
      };
}

class StudentModel {
  final String id;
  final String name;
  final String phone;
  final String grade;
  const StudentModel({required this.id, required this.name, required this.phone, required this.grade});
  factory StudentModel.fromMap(Map<String, dynamic> map) => StudentModel(
        id: _str(map['id']),
        name: _str(map['name']),
        phone: _str(map['phone']),
        grade: _str(map['grade']),
      );
  Map<String, dynamic> toMap() => {'id': id, 'name': name, 'phone': phone, 'grade': grade};
}

class BootstrapData {
  final Map<String, dynamic> settings;
  final List<CategoryModel> categories;
  final List<SubcategoryModel> subcategories;
  final List<StoreItem> items;
  final List<BannerModel> banners;
  final List<NotificationModel> notifications;
  final List<ProductReviewModel> reviews;
  final List<LibraryModel> libraries;
  final List<DeliveryAreaModel> deliveryAreas;
  final Map<String, String> teacherNames;

  const BootstrapData({
    required this.settings,
    required this.categories,
    required this.subcategories,
    required this.items,
    required this.banners,
    required this.notifications,
    required this.reviews,
    required this.libraries,
    required this.deliveryAreas,
    this.teacherNames = const {},
  });

  factory BootstrapData.fromMap(Map<String, dynamic> map) {
    List<Map<String, dynamic>> maps(dynamic value) => value is List
        ? value.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : <Map<String, dynamic>>[];
    final variants = maps(map['productVariants']).map(VariantModel.fromMap).toList();
    final products = maps(map['products']).map((e) => StoreItem.product(e, variants));
    final booklets = maps(map['booklets']).map(StoreItem.booklet);
    final accountMap = map['accounts'] is Map ? Map<String, dynamic>.from(map['accounts'] as Map) : <String, dynamic>{};
    return BootstrapData(
      settings: map['settings'] is Map ? Map<String, dynamic>.from(map['settings'] as Map) : <String, dynamic>{},
      categories: maps(map['categories']).map(CategoryModel.fromMap).toList()..sort((a, b) => a.sortOrder.compareTo(b.sortOrder)),
      subcategories: maps(map['productSubcategories']).map(SubcategoryModel.fromMap).toList()..sort((a, b) => a.sortOrder.compareTo(b.sortOrder)),
      items: [...booklets, ...products],
      banners: maps(map['banners']).map(BannerModel.fromMap).where((e) => e.isVisible).toList(),
      notifications: maps(map['notifications']).map(NotificationModel.fromMap).toList(),
      reviews: maps(map['productReviews']).map(ProductReviewModel.fromMap).toList(),
      libraries: maps(accountMap['libraries']).map(LibraryModel.fromMap).toList(),
      deliveryAreas: maps(map['deliveryAreas']).map(DeliveryAreaModel.fromMap).toList(),
      teacherNames: {
        for (final t in maps(accountMap['teachers']))
          if (_str(t['id']).isNotEmpty && _str(t['name']).isNotEmpty) _str(t['id']): _str(t['name']),
      },
    );
  }
}
