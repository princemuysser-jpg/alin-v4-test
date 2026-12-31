import 'dart:async';
import 'dart:math';
import '../core/pack_pricing.dart';
import '../widgets/delivery_time_field.dart';
import '../core/business_format.dart';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/banner_schedule.dart';
import '../core/category_icon_key.dart';
import '../core/optimized_store_media.dart';
import '../data/business_repository.dart';
import '../widgets/banner_schedule_fields.dart';
import '../widgets/business_brand.dart';
import '../widgets/category_icons_card.dart';
import '../widgets/content_identity.dart';

enum StoreManagementTab { products, categories, banners }

class AdminStoreManagementScreen extends StatefulWidget {
  final BusinessRepository repository;
  final StoreManagementTab initialTab;

  const AdminStoreManagementScreen({
    super.key,
    required this.repository,
    this.initialTab = StoreManagementTab.products,
  });

  @override
  State<AdminStoreManagementScreen> createState() =>
      _AdminStoreManagementScreenState();
}

class _AdminStoreManagementScreenState
    extends State<AdminStoreManagementScreen>
    with SingleTickerProviderStateMixin {
  static const _bucket = 'alin-files';

  late final TabController tabs = TabController(
    length: 3,
    vsync: this,
    initialIndex: widget.initialTab.index,
  )..addListener(() {
      if (mounted) setState(() {});
    });

  static const _tabSections = [
    ContentSection.products,
    ContentSection.categories,
    ContentSection.banners,
  ];

  ContentIdentity get _identity =>
      ContentIdentity.of(_tabSections[tabs.index]);

  // Colours of the section on screen, for cards inside each tab.
  static final _products$ = ContentIdentity.of(ContentSection.products);
  static final _categories$ = ContentIdentity.of(ContentSection.categories);
  static final _banners$ = ContentIdentity.of(ContentSection.banners);

  bool loading = true;
  String? error;
  String productSearch = '';
  String productType = 'all';
  List<Map<String, dynamic>> products = [];
  List<Map<String, dynamic>> categories = [];
  List<Map<String, dynamic>> subcategories = [];
  List<Map<String, dynamic>> suppliers = [];
  List<Map<String, dynamic>> banners = [];
  Map<String, String> categoryIcons = {};

  SupabaseClient get client => widget.repository.client;

  @override
  void initState() {
    super.initState();
    load();
  }

  String _id(String prefix) {
    final now = DateTime.now().microsecondsSinceEpoch;
    final salt = Random().nextInt(999999).toString().padLeft(6, '0');
    return '$prefix$now$salt';
  }

  num _n(dynamic value) => num.tryParse('$value') ?? 0;
  String _money(dynamic value) => BusinessFormat.money(value);

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final values = await Future.wait([
        _products(),
        client
            .from('categories')
            .select('id,type,name,status,sort_order,created_at,updated_at')
            .order('sort_order')
            .order('name'),
        client
            .from('product_subcategories')
            .select(
              'id,parent_category_id,name,status,sort_order,created_at,updated_at',
            )
            .order('sort_order')
            .order('name'),
        client
            .from('banners')
            .select(
              'id,title,subtitle,image_path,image_url,link_url,button_text,placement,active,status,sort_order,starts_at,ends_at,created_at,updated_at',
            )
            .order('sort_order')
            .order('created_at', ascending: false),
      ]);
      if (!mounted) return;
      setState(() {
        products = values[0].cast<Map<String, dynamic>>();
        categories = values[1].cast<Map<String, dynamic>>();
        subcategories = (values[2] as List).cast<Map<String, dynamic>>();
        banners = (values[3] as List).cast<Map<String, dynamic>>();
      });
      unawaited(_loadSuppliers());
      unawaited(_loadCategoryIcons());
    } catch (e) {
      if (!mounted) return;
      setState(() => error = '$e'.replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _loadSuppliers() async {
    try {
      final raw = await client
          .from('accounts')
          .select('id,name,status')
          .eq('role', 'supplier')
          .isFilter('deleted_at', null)
          .order('name');
      if (!mounted) return;
      setState(() => suppliers = (raw as List).cast<Map<String, dynamic>>());
    } catch (_) {
      // Before database step 038 there are no supplier accounts.
    }
  }

  Future<void> _loadCategoryIcons() async {
    try {
      final raw = await client
          .from('settings')
          .select('key,value')
          .like('key', '${CategoryIconKey.prefix}%');
      if (!mounted) return;
      setState(() {
        categoryIcons = {
          for (final row in (raw as List).cast<Map<String, dynamic>>())
            '${row['key']}': '${row['value'] ?? ''}'.trim(),
        };
      });
    } catch (_) {
      // The sections stay usable; the tiles just show their symbols.
    }
  }

  CategoryIconItem _iconItem(Map<String, dynamic> row) => CategoryIconItem(
        id: '${row['id']}',
        type: '${row['type'] ?? ''}',
        name: '${row['name'] ?? ''}',
        active: '${row['status']}' == 'active',
      );

  String _iconUrl(CategoryIconItem item) =>
      _publicImage(categoryIcons[item.key]);

  Future<String?> _saveCategoryIcon(CategoryIconItem item, String path) async {
    try {
      await client.from('settings').upsert(
        {'key': item.key, 'value': path},
        onConflict: 'key',
      );
      if (mounted) setState(() => categoryIcons[item.key] = path);
      return null;
    } catch (e) {
      return '$e'.replaceFirst('Exception: ', '');
    }
  }

  Future<void> _categoryIconDialog(CategoryIconItem item) async {
    PlatformFile? file;
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => CategoryIconDialog(
        item: item,
        imageUrl: _iconUrl(item),
        onPick: () async {
          final result = await FilePicker.platform.pickFiles(
            type: FileType.custom,
            allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp'],
            withData: true,
            allowMultiple: false,
          );
          if (result == null || result.files.isEmpty) return null;
          final bytes = result.files.single.bytes;
          if (bytes == null || bytes.isEmpty) {
            throw Exception('تعذر قراءة الصورة');
          }
          if (bytes.length > 5 * 1024 * 1024) {
            throw Exception('حجم الصورة لازم يكون أقل من 5 ميكا');
          }
          file = result.files.single;
          return bytes;
        },
        onSave: () async {
          try {
            final path = await _uploadPicked(file!, 'products', maxSide: 640);
            return await _saveCategoryIcon(item, path);
          } catch (e) {
            return '$e'
                .replaceFirst('Exception: ', '')
                .replaceFirst('FormatException: ', '');
          }
        },
        onClear: () => _saveCategoryIcon(item, ''),
      ),
    );
    if (saved == true) _snack('تم تبديل أيقونة ${item.name}');
  }

  String _publicImage(dynamic value) {
    final path = '${value ?? ''}'.trim();
    if (path.isEmpty) return '';
    if (path.startsWith('http://') || path.startsWith('https://')) return path;
    return client.storage.from(_bucket).getPublicUrl(path);
  }

  Future<String?> _pickAndUpload(String folder) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp'],
      withData: true,
      allowMultiple: false,
    );
    if (result == null || result.files.isEmpty) return null;
    return _uploadPicked(result.files.single, folder);
  }

  /// Picks up to [maxCount] images at once and uploads them in order.
  Future<List<String>> _pickAndUploadMany(String folder, int maxCount) async {
    if (maxCount <= 0) return const [];
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp'],
      withData: true,
      allowMultiple: true,
    );
    if (result == null || result.files.isEmpty) return const [];
    final paths = <String>[];
    for (final file in result.files.take(maxCount)) {
      paths.add(await _uploadPicked(file, folder));
    }
    return paths;
  }

  Future<String> _uploadPicked(
    PlatformFile file,
    String folder, {
    int maxSide = 1600,
  }) async {
    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) throw Exception('تعذر قراءة الصورة');
    if (bytes.length > 5 * 1024 * 1024) {
      throw Exception('حجم الصورة يجب أن يكون أقل من 5MB');
    }
    final prepared = OptimizedStoreMedia.fromBytes(
      Uint8List.fromList(bytes),
      sourceExtension: (file.extension ?? 'png').toLowerCase(),
      maxFullSide: maxSide,
    );
    final stem =
        '$folder/${DateTime.now().millisecondsSinceEpoch}-${Random().nextInt(99999)}';
    final path = '$stem.full.${prepared.fullExtension}';
    final thumbPath = '$stem.thumb.webp';
    await client.storage.from(_bucket).uploadBinary(
      path,
      prepared.fullBytes,
      fileOptions: FileOptions(
        contentType: prepared.fullContentType,
        upsert: false,
        cacheControl: '604800',
      ),
    );
    // Thumbnails are optional; a failed secondary upload cannot break product creation.
    try {
      await client.storage.from(_bucket).uploadBinary(
        thumbPath,
        prepared.thumbnailBytes,
        fileOptions: const FileOptions(
          contentType: 'image/webp',
          upsert: false,
          cacheControl: '604800',
        ),
      );
    } catch (_) {
      // Fall back to the full image for the storefront.
    }
    return path;
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: _identity.theme(Theme.of(context)),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('المتجر والمحتوى'),
          actions: [
            IconButton(
              tooltip: 'تحديث',
              onPressed: load,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
          bottom: TabBar(
            controller: tabs,
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
            tabs: const [
              Tab(icon: Icon(Icons.inventory_2_rounded), text: 'المنتجات'),
              Tab(icon: Icon(Icons.category_rounded), text: 'الأقسام'),
              Tab(icon: Icon(Icons.campaign_rounded), text: 'الإعلانات'),
            ],
          ),
        ),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : error != null
            ? _errorView()
            : TabBarView(
                controller: tabs,
                children: [_productsTab(), _categoriesTab(), _bannersTab()],
              ),
      ),
    );
  }

  @override
  void dispose() {
    tabs.dispose();
    super.dispose();
  }

  Widget _errorView() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(error!, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton(onPressed: load, child: const Text('إعادة المحاولة')),
        ],
      ),
    ),
  );

  List<Map<String, dynamic>> get _visibleProducts {
    final q = productSearch.trim().toLowerCase();
    return products.where((row) {
      if (row['deleted_at'] != null) return false;
      final type = '${row['type'] ?? ''}'.toLowerCase();
      if (productType != 'all' && type != productType) return false;
      if (q.isEmpty) return true;
      final text =
          '${row['name'] ?? ''} ${row['title'] ?? ''} ${row['category'] ?? ''} ${row['description'] ?? ''}'
              .toLowerCase();
      return text.contains(q);
    }).toList();
  }

  Widget _productsTab() {
    final rows = _visibleProducts;
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ContentHero(
            section: ContentSection.products,
            stats: [
              ContentStat('كل المنتجات', '${products.length}'),
              ContentStat(
                'منشورة',
                '${products.where((p) => '${p['status'] ?? 'published'}' == 'published').length}',
              ),
              ContentStat('مخزون قليل', '${_lowStockCount()}'),
            ],
            actionLabel: 'إضافة منتج',
            onAction: () => _productDialog(),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: LayoutBuilder(
                builder: (context, c) {
                  final search = TextField(
                    onChanged: (v) => setState(() => productSearch = v),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search_rounded),
                      labelText: 'بحث بالاسم أو القسم',
                    ),
                  );
                  final type = DropdownButtonFormField<String>(
                    initialValue: productType,
                    decoration: const InputDecoration(labelText: 'النوع'),
                    items: const [
                      DropdownMenuItem(value: 'all', child: Text('الكل')),
                      DropdownMenuItem(
                        value: 'stationery',
                        child: Text('قرطاسية'),
                      ),
                      DropdownMenuItem(value: 'gift', child: Text('هدايا')),
                    ],
                    onChanged: (v) => setState(() => productType = v ?? 'all'),
                  );
                  if (c.maxWidth >= 720) {
                    return Row(
                      children: [
                        Expanded(flex: 2, child: search),
                        const SizedBox(width: 10),
                        Expanded(child: type),
                      ],
                    );
                  }
                  return Column(
                    children: [search, const SizedBox(height: 10), type],
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (rows.isEmpty)
            _empty('لا توجد منتجات')
          else
            ...rows.map(_productCard),
        ],
      ),
    );
  }

  Widget _productCard(Map<String, dynamic> row) {
    final image = _publicImage(row['image_path']);
    final status = '${row['status'] ?? 'published'}';
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 76,
              height: 76,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: _products$.soft,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _products$.accent.withValues(alpha: .20),
                ),
              ),
              child: image.isEmpty
                  ? Icon(
                      Icons.shopping_bag_rounded,
                      size: 30,
                      color: _products$.accent,
                    )
                  : Image.network(
                      image,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) =>
                          const Icon(Icons.broken_image_outlined),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${row['name'] ?? row['title'] ?? 'منتج'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      _statusChip(
                        status == 'published' ? 'منشور' : 'مخفي',
                        active: status == 'published',
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${_typeLabel(row['type'])} • ${row['category'] ?? 'بدون قسم'}',
                    style: const TextStyle(color: BusinessBrand.muted),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      Text(
                        'السعر: ${_money(row['sale_price'] ?? row['price'])}',
                      ),
                      if (_n(row['pack_size']) >= 2 && _n(row['pack_price']) > 0)
                        Text(
                          'سيت ${_n(row['pack_size']).round()}: ${_money(row['pack_price'])}',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      Text('المخزون: ${_n(row['stock']).round()}'),
                      if (_n(row['stock']) <= _n(row['low_stock_limit']))
                        const Text(
                          'مخزون منخفض',
                          style: TextStyle(
                            color: Colors.deepOrange,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              onSelected: (value) async {
                if (value == 'edit') await _productDialog(existing: row);
                if (value == 'toggle') await _toggleProduct(row);
                if (value == 'delete') await _deleteProduct(row);
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'edit', child: Text('تعديل')),
                PopupMenuItem(
                  value: 'toggle',
                  child: Text(status == 'published' ? 'إخفاء' : 'نشر'),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Text('حذف', style: TextStyle(color: Colors.red)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _productDialog({Map<String, dynamic>? existing}) async {
    final name = TextEditingController(text: '${existing?['name'] ?? ''}');
    final price = TextEditingController(text: '${existing?['price'] ?? ''}');
    final salePrice = TextEditingController(
      text: '${existing?['sale_price'] ?? ''}',
    );
    String plain(dynamic v) {
      final n = num.tryParse('${v ?? ''}');
      return n == null || n <= 0 ? '' : '${n == n.roundToDouble() ? n.round() : n}';
    }

    final packSize = TextEditingController(text: plain(existing?['pack_size']));
    final packPrice = TextEditingController(text: plain(existing?['pack_price']));
    bool sellsPack = packSize.text.isNotEmpty && packPrice.text.isNotEmpty;
    final stock = TextEditingController(text: '${existing?['stock'] ?? 0}');
    final lowStock = TextEditingController(
      text: '${existing?['low_stock_limit'] ?? 5}',
    );
    final description = TextEditingController(
      text: '${existing?['description'] ?? ''}',
    );
    final details = TextEditingController(
      text: '${existing?['details'] ?? ''}',
    );
    final deliveryTime = TextEditingController(
      text: '${existing?['delivery_time'] ?? ''}',
    );

    String type = '${existing?['type'] ?? 'stationery'}';
    if (!['stationery', 'gift'].contains(type)) type = 'stationery';
    String supplierId = '${existing?['supplier_type']}' == 'supplier'
        ? '${existing?['supplier_account_id'] ?? ''}'
        : '';
    if (!suppliers.any((s) => '${s['id']}' == supplierId)) supplierId = '';
    final supplierShare = TextEditingController(
      text: supplierId.isEmpty
          ? '70'
          : '${num.tryParse('${existing?['supplier_share_percent']}')?.round() ?? 70}',
    );
    String? categoryId = '${existing?['category_id'] ?? ''}'.trim().isEmpty
        ? null
        : '${existing?['category_id']}';
    String? subcategoryId =
        '${existing?['subcategory_id'] ?? ''}'.trim().isEmpty
        ? null
        : '${existing?['subcategory_id']}';
    String status = '${existing?['status'] ?? 'published'}';
    if (!['published', 'hidden', 'draft'].contains(status))
      status = 'published';
    const maxImages = 5;
    final images = <String>[
      ...((existing?['images'] is List) ? existing!['images'] as List : const [])
          .map((e) => '$e'.trim())
          .where((e) => e.isNotEmpty),
    ];
    final legacyImage = '${existing?['image_path'] ?? ''}'.trim();
    if (legacyImage.isNotEmpty && !images.contains(legacyImage)) {
      images.insert(0, legacyImage);
    }
    if (images.length > maxImages) images.removeRange(maxImages, images.length);
    bool uploading = false;

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) {
          final typeCategories = categories
              .where(
                (c) => '${c['type']}' == type && '${c['status']}' == 'active',
              )
              .toList();
          if (categoryId != null &&
              !typeCategories.any((c) => '${c['id']}' == categoryId)) {
            categoryId = null;
            subcategoryId = null;
          }
          final subs = subcategories
              .where(
                (s) =>
                    categoryId != null &&
                    '${s['parent_category_id']}' == categoryId &&
                    '${s['status']}' == 'active',
              )
              .toList();
          if (subcategoryId != null &&
              !subs.any((s) => '${s['id']}' == subcategoryId)) {
            subcategoryId = null;
          }
          return AlertDialog(
            title: Text(existing == null ? 'إضافة منتج' : 'تعديل المنتج'),
            content: SizedBox(
              width: 650,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: name,
                      decoration: const InputDecoration(
                        labelText: 'اسم المنتج *',
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: type,
                      decoration: const InputDecoration(labelText: 'النوع'),
                      items: const [
                        DropdownMenuItem(
                          value: 'stationery',
                          child: Text('قرطاسية'),
                        ),
                        DropdownMenuItem(value: 'gift', child: Text('هدايا')),
                      ],
                      onChanged: (v) {
                        if (v == null) return;
                        setLocal(() {
                          type = v;
                          categoryId = null;
                          subcategoryId = null;
                        });
                      },
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String?>(
                      initialValue: categoryId,
                      decoration: const InputDecoration(labelText: 'القسم'),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('بدون قسم'),
                        ),
                        ...typeCategories.map(
                          (c) => DropdownMenuItem<String?>(
                            value: '${c['id']}',
                            child: Text('${c['name']}'),
                          ),
                        ),
                      ],
                      onChanged: (v) => setLocal(() {
                        categoryId = v;
                        subcategoryId = null;
                      }),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String?>(
                      initialValue: subcategoryId,
                      decoration: const InputDecoration(
                        labelText: 'الشعبة الفرعية',
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('بدون شعبة'),
                        ),
                        ...subs.map(
                          (s) => DropdownMenuItem<String?>(
                            value: '${s['id']}',
                            child: Text('${s['name']}'),
                          ),
                        ),
                      ],
                      onChanged: (v) => setLocal(() => subcategoryId = v),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: price,
                            keyboardType: TextInputType.number,
                            onChanged: (_) => setLocal(() {}),
                            decoration: const InputDecoration(
                              labelText: 'سعر القطعة *',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: salePrice,
                            keyboardType: TextInputType.number,
                            onChanged: (_) => setLocal(() {}),
                            decoration: const InputDecoration(
                              labelText: 'سعر العرض (اختياري)',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: sellsPack,
                      onChanged: (v) => setLocal(() => sellsPack = v),
                      title: const Text(
                        'ينباع بالسيت هم (جملة)',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: const Text('الطالب يختار: قطعة وحدة لو سيت'),
                    ),
                    if (sellsPack) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: packSize,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => setLocal(() {}),
                              decoration: const InputDecoration(
                                labelText: 'عدد القطع *',
                                hintText: '12',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: packPrice,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => setLocal(() {}),
                              decoration: const InputDecoration(
                                labelText: 'سعر السيت *',
                                hintText: '4000',
                              ),
                            ),
                          ),
                        ],
                      ),
                      Builder(builder: (_) {
                        final text = packSummary(
                          unitPrice: _n(salePrice.text) > 0
                              ? _n(salePrice.text)
                              : _n(price.text),
                          packSize: int.tryParse(packSize.text.trim()) ?? 0,
                          packPrice: _n(packPrice.text),
                        );
                        if (text == null) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Text(text, style: const TextStyle(
                              fontSize: 12.5, height: 1.5, fontWeight: FontWeight.w700,
                              color: Color(0xFF0B625E))),
                          ),
                        );
                      }),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: stock,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'المخزون',
                              helperText: 'عدد القطع كلها',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: lowStock,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'تنبيه المخزون عند',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: description,
                      minLines: 2,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'الوصف',
                        helperText: 'يطلع للطالب بصفحة المنتج',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: details,
                      minLines: 2,
                      maxLines: 5,
                      decoration: const InputDecoration(
                        labelText: 'التفاصيل',
                        helperText: 'تطلع تحت الوصف بصفحة المنتج',
                      ),
                    ),
                    const SizedBox(height: 10),
                    DeliveryTimeField(controller: deliveryTime),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: supplierId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'المورّد (البضاعة عند منو؟)',
                        helperText: 'إذا البضاعة عند مورّد، حقه ينحسب لحاله من كل بيعة',
                      ),
                      items: [
                        const DropdownMenuItem(value: '', child: Text('منصة آلين (البضاعة عندي)')),
                        for (final s in suppliers)
                          DropdownMenuItem(value: '${s['id']}', child: Text('${s['name']}')),
                      ],
                      onChanged: (v) => setLocal(() => supplierId = v ?? ''),
                    ),
                    if (supplierId.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      TextField(
                        controller: supplierShare,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setLocal(() {}),
                        decoration: InputDecoration(
                          labelText: 'نسبة المورّد من سعر البيع %',
                          suffixText: '%',
                          helperMaxLines: 3,
                          helperText: () {
                            final pct = num.tryParse(supplierShare.text.trim()) ?? 0;
                            final sale = _n(salePrice.text) > 0 ? _n(salePrice.text) : _n(price.text);
                            if (sale <= 0 || pct <= 0) return null;
                            final his = (sale * pct / 100).round();
                            final set = sellsPack ? _n(packPrice.text) : 0;
                            final hisSet = (set * pct / 100).round();
                            return 'من كل قطعة: المورّد ياخذ $his وانت ${(sale - his).round()}'
                                '${set > 0 ? '\nمن كل سيت: المورّد ياخذ $hisSet وانت ${(set - hisSet).round()}' : ''}';
                          }(),
                        ),
                      ),
                    ],
                    if (suppliers.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 4),
                        child: Text('حتى تربط مادة بمورّد، سوّي حساب نوعه «مورّد قرطاسية».',
                          style: TextStyle(fontSize: 12, color: Color(0xFF667085))),
                      ),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      initialValue: status,
                      decoration: const InputDecoration(labelText: 'الحالة'),
                      items: const [
                        DropdownMenuItem(
                          value: 'published',
                          child: Text('منشور'),
                        ),
                        DropdownMenuItem(value: 'hidden', child: Text('مخفي')),
                        DropdownMenuItem(value: 'draft', child: Text('مسودة')),
                      ],
                      onChanged: (v) {
                        if (v != null) setLocal(() => status = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            images.isEmpty
                                ? 'لا توجد صور للمنتج'
                                : 'صور المنتج ${images.length} من $maxImages',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: uploading || images.length >= maxImages
                              ? null
                              : () async {
                                  setLocal(() => uploading = true);
                                  try {
                                    final paths = await _pickAndUploadMany(
                                      'products',
                                      maxImages - images.length,
                                    );
                                    if (paths.isNotEmpty) {
                                      setLocal(() => images.addAll(paths));
                                    }
                                  } catch (e) {
                                    if (mounted) {
                                      _snack(
                                        '$e'.replaceFirst('Exception: ', ''),
                                      );
                                    }
                                  } finally {
                                    setLocal(() => uploading = false);
                                  }
                                },
                          icon: uploading
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.add_photo_alternate_rounded),
                          label: Text(uploading ? 'جاري الرفع' : 'إضافة صور'),
                        ),
                      ],
                    ),
                    if (images.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (var i = 0; i < images.length; i++)
                            _ProductImageTile(
                              key: ValueKey(images[i]),
                              url: _publicImage(images[i]),
                              isMain: i == 0,
                              onMakeMain: i == 0
                                  ? null
                                  : () => setLocal(() {
                                      final picked = images.removeAt(i);
                                      images.insert(0, picked);
                                    }),
                              onRemove: () =>
                                  setLocal(() => images.removeAt(i)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'الصورة الأولى هي الرئيسية. اضغط على أي صورة حتى تصير الرئيسية.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: uploading
                    ? null
                    : () {
                        if (name.text.trim().isEmpty || _n(price.text) <= 0) {
                          _snack('اكتب اسم المنتج وسعراً صحيحاً');
                          return;
                        }
                        final setSize = int.tryParse(packSize.text.trim()) ?? 0;
                        final setPrice = _n(packPrice.text);
                        if (sellsPack && (setSize < 2 || setPrice <= 0)) {
                          _snack('اكتب عدد القطع بالسيت (2 أو أكثر) وسعر السيت');
                          return;
                        }
                        final share = num.tryParse(supplierShare.text.trim()) ?? 0;
                        if (supplierId.isNotEmpty && (share <= 0 || share > 100)) {
                          _snack('نسبة المورّد لازم تكون بين 1 و100');
                          return;
                        }
                        final category = categoryId == null
                            ? null
                            : categories
                                  .cast<Map<String, dynamic>?>()
                                  .firstWhere(
                                    (c) => '${c?['id']}' == categoryId,
                                    orElse: () => null,
                                  );
                        Navigator.pop(dialogContext, {
                          'name': name.text.trim(),
                          'title': name.text.trim(),
                          'type': type,
                          'category_id': categoryId,
                          'category': category?['name'],
                          'subcategory_id': subcategoryId,
                          'price': _n(price.text),
                          'sale_price': salePrice.text.trim().isEmpty
                              ? null
                              : _n(salePrice.text),
                          'pack_size': sellsPack ? setSize : null,
                          'pack_price': sellsPack ? setPrice : null,
                          'stock': _n(stock.text),
                          'low_stock_limit': _n(lowStock.text),
                          'description': description.text.trim(),
                          'details': details.text.trim(),
                          ...deliveryTimeValue(deliveryTime.text, existing),
                          'image_path': images.isEmpty ? null : images.first,
                          'images': List<String>.of(images),
                          'status': status,
                          if (supplierId.isNotEmpty) ...{
                            'supplier_type': 'supplier',
                            'supplier_account_id': supplierId,
                            'supplier_share_percent': share,
                            'platform_share_percent': 100 - share,
                          } else if (suppliers.isNotEmpty ||
                              '${existing?['supplier_type']}' == 'supplier') ...{
                            'supplier_type': 'platform',
                            'supplier_account_id': null,
                            'supplier_share_percent': 0,
                            'platform_share_percent': 100,
                          },
                          'updated_at': DateTime.now()
                              .toUtc()
                              .toIso8601String(),
                        });
                      },
                child: const Text('حفظ'),
              ),
            ],
          );
        },
      ),
    );

    name.dispose();
    price.dispose();
    salePrice.dispose();
    stock.dispose();
    lowStock.dispose();
    description.dispose();
    details.dispose();
    deliveryTime.dispose();
    supplierShare.dispose();
    packSize.dispose();
    packPrice.dispose();

    if (result == null) return;
    try {
      if (existing == null) {
        await client.from('products').insert({
          'id': _id('PRD'),
          ...result,
          'created_at': DateTime.now().toUtc().toIso8601String(),
        });
      } else {
        await client
            .from('products')
            .update(result)
            .eq('id', '${existing['id']}');
      }
      await load();
      _snack(existing == null ? 'تمت إضافة المنتج' : 'تم تحديث المنتج');
    } catch (e) {
      _snack(deliveryTimeSaveError(e));
    }
  }

  Future<List<dynamic>> _products() async {
    const columns =
        'id,name,title,type,category,category_id,subcategory_id,price,sale_price,pack_price,pack_size,stock,low_stock_limit,description,details,image_path,images,status,deleted_at,created_at,updated_at,supplier_type,supplier_account_id,supplier_share_percent,supplier_name';
    Future<List<dynamic>> read(String select) async => await client
        .from('products')
        .select(select)
        .order('created_at', ascending: false);
    try {
      return await read('$columns,delivery_time');
    } catch (error) {
      // Before database step 027 the delivery_time column does not exist yet.
      if (!'$error'.contains('delivery_time')) rethrow;
      return read(columns);
    }
  }

  Future<void> _toggleProduct(Map<String, dynamic> row) async {
    final published = '${row['status']}' == 'published';
    try {
      await client
          .from('products')
          .update({
            'status': published ? 'hidden' : 'published',
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', '${row['id']}');
      await load();
    } catch (e) {
      _snack('$e'.replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _deleteProduct(Map<String, dynamic> row) async {
    final ok = await _confirm(
      'حذف المنتج',
      'هل تريد حذف هذا المنتج من المتجر؟',
    );
    if (!ok) return;
    try {
      await client
          .from('products')
          .update({
            'deleted_at': DateTime.now().toUtc().toIso8601String(),
            'status': 'archived',
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', '${row['id']}');
      await load();
      _snack('تم حذف المنتج');
    } catch (e) {
      _snack('$e'.replaceFirst('Exception: ', ''));
    }
  }

  Widget _categoriesTab() {
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ContentHero(
            section: ContentSection.categories,
            stats: [
              ContentStat('الأقسام', '${categories.length}'),
              ContentStat('الشعب', '${subcategories.length}'),
              ContentStat(
                'فعّالة',
                '${categories.where((c) => '${c['status']}' == 'active').length}',
              ),
            ],
            actionLabel: 'إضافة قسم',
            onAction: () => _categoryDialog(),
          ),
          const SizedBox(height: 14),
          if (categories.isNotEmpty) ...[
            CategoryIconsCard(
              accent: _categories$.accent,
              items: [
                ...categories.map(_iconItem),
                CategoryIconItem.dealsItem,
              ],
              imageUrl: _iconUrl,
              onEdit: _categoryIconDialog,
            ),
            const SizedBox(height: 14),
          ],
          if (categories.isEmpty)
            _empty('لا توجد أقسام')
          else
            ...categories.map(_categoryCard),
        ],
      ),
    );
  }

  Widget _categoryCard(Map<String, dynamic> row) {
    final subs = subcategories
        .where((s) => '${s['parent_category_id']}' == '${row['id']}')
        .toList();
    final active = '${row['status']}' == 'active';
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ExpansionTile(
        leading: CategoryIconTile(
          item: _iconItem(row),
          imageUrl: _iconUrl(_iconItem(row)),
          size: 46,
        ),
        title: Text(
          '${row['name']}',
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        subtitle: Text(
          '${_typeLabel(row['type'])} • الترتيب ${row['sort_order'] ?? 0}',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _statusChip(active ? 'فعال' : 'مخفي', active: active),
            PopupMenuButton<String>(
              onSelected: (value) async {
                if (value == 'edit') await _categoryDialog(existing: row);
                if (value == 'icon') await _categoryIconDialog(_iconItem(row));
                if (value == 'toggle') await _toggleCategory(row);
                if (value == 'sub') await _subcategoryDialog(row);
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'edit', child: Text('تعديل القسم')),
                const PopupMenuItem(value: 'icon', child: Text('تبديل الأيقونة')),
                const PopupMenuItem(value: 'sub', child: Text('إضافة شعبة')),
                PopupMenuItem(
                  value: 'toggle',
                  child: Text(active ? 'إخفاء القسم' : 'تفعيل القسم'),
                ),
              ],
            ),
          ],
        ),
        children: [
          if (subs.isEmpty)
            const ListTile(title: Text('لا توجد شعب فرعية'))
          else
            ...subs.map(
              (sub) => ListTile(
                leading: const Icon(Icons.subdirectory_arrow_left_rounded),
                title: Text('${sub['name']}'),
                subtitle: Text('الترتيب ${sub['sort_order'] ?? 0}'),
                trailing: Wrap(
                  spacing: 4,
                  children: [
                    IconButton(
                      tooltip: 'تعديل',
                      onPressed: () => _subcategoryDialog(row, existing: sub),
                      icon: const Icon(Icons.edit_rounded),
                    ),
                    IconButton(
                      tooltip: 'حذف',
                      onPressed: () => _deleteSubcategory(sub),
                      icon: const Icon(Icons.delete_outline_rounded),
                    ),
                  ],
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonalIcon(
                onPressed: () => _subcategoryDialog(row),
                icon: const Icon(Icons.add_rounded),
                label: const Text('إضافة شعبة'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _categoryDialog({Map<String, dynamic>? existing}) async {
    final name = TextEditingController(text: '${existing?['name'] ?? ''}');
    final order = TextEditingController(
      text: '${existing?['sort_order'] ?? 10}',
    );
    String type = '${existing?['type'] ?? 'stationery'}';
    if (!['booklet', 'stationery', 'gift'].contains(type)) type = 'stationery';
    String status = '${existing?['status'] ?? 'active'}';

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text(existing == null ? 'إضافة قسم' : 'تعديل القسم'),
          content: SizedBox(
            width: 480,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'اسم القسم *'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: type,
                  decoration: const InputDecoration(labelText: 'نوع القسم'),
                  items: const [
                    DropdownMenuItem(value: 'booklet', child: Text('ملازم')),
                    DropdownMenuItem(
                      value: 'stationery',
                      child: Text('قرطاسية / كتب'),
                    ),
                    DropdownMenuItem(value: 'gift', child: Text('هدايا')),
                  ],
                  onChanged: (v) {
                    if (v != null) setLocal(() => type = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: order,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'الترتيب'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: status,
                  decoration: const InputDecoration(labelText: 'الحالة'),
                  items: const [
                    DropdownMenuItem(value: 'active', child: Text('فعال')),
                    DropdownMenuItem(value: 'inactive', child: Text('مخفي')),
                  ],
                  onChanged: (v) {
                    if (v != null) setLocal(() => status = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () {
                if (name.text.trim().isEmpty) {
                  _snack('اكتب اسم القسم');
                  return;
                }
                Navigator.pop(dialogContext, {
                  'name': name.text.trim(),
                  'type': type,
                  'status': status,
                  'sort_order': int.tryParse(order.text) ?? 10,
                  'updated_at': DateTime.now().toUtc().toIso8601String(),
                });
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    order.dispose();
    if (result == null) return;
    try {
      if (existing == null) {
        await client.from('categories').insert({
          'id': _id('CAT-'),
          ...result,
          'created_at': DateTime.now().toUtc().toIso8601String(),
        });
      } else {
        await client
            .from('categories')
            .update(result)
            .eq('id', '${existing['id']}');
      }
      await load();
      _snack(existing == null ? 'تمت إضافة القسم' : 'تم تحديث القسم');
    } catch (e) {
      _snack('$e'.replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _toggleCategory(Map<String, dynamic> row) async {
    final active = '${row['status']}' == 'active';
    try {
      await client
          .from('categories')
          .update({
            'status': active ? 'inactive' : 'active',
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', '${row['id']}');
      await load();
    } catch (e) {
      _snack('$e'.replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _subcategoryDialog(
    Map<String, dynamic> category, {
    Map<String, dynamic>? existing,
  }) async {
    final name = TextEditingController(text: '${existing?['name'] ?? ''}');
    final order = TextEditingController(
      text: '${existing?['sort_order'] ?? 10}',
    );
    String status = '${existing?['status'] ?? 'active'}';
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text(
            existing == null
                ? 'إضافة شعبة إلى ${category['name']}'
                : 'تعديل الشعبة',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'اسم الشعبة *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: order,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'الترتيب'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: status,
                decoration: const InputDecoration(labelText: 'الحالة'),
                items: const [
                  DropdownMenuItem(value: 'active', child: Text('فعال')),
                  DropdownMenuItem(value: 'inactive', child: Text('مخفي')),
                ],
                onChanged: (v) {
                  if (v != null) setLocal(() => status = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () {
                if (name.text.trim().isEmpty) return;
                Navigator.pop(dialogContext, {
                  'parent_category_id': '${category['id']}',
                  'name': name.text.trim(),
                  'status': status,
                  'sort_order': int.tryParse(order.text) ?? 10,
                  'updated_at': DateTime.now().toUtc().toIso8601String(),
                });
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    order.dispose();
    if (result == null) return;
    try {
      if (existing == null) {
        await client.from('product_subcategories').insert({
          ...result,
          'created_at': DateTime.now().toUtc().toIso8601String(),
        });
      } else {
        await client
            .from('product_subcategories')
            .update(result)
            .eq('id', '${existing['id']}');
      }
      await load();
      _snack(existing == null ? 'تمت إضافة الشعبة' : 'تم تحديث الشعبة');
    } catch (e) {
      _snack('$e'.replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _deleteSubcategory(Map<String, dynamic> row) async {
    final ok = await _confirm('حذف الشعبة', 'هل تريد حذف هذه الشعبة؟');
    if (!ok) return;
    try {
      await client
          .from('product_subcategories')
          .delete()
          .eq('id', '${row['id']}');
      await load();
      _snack('تم حذف الشعبة');
    } catch (e) {
      _snack('$e'.replaceFirst('Exception: ', ''));
    }
  }

  Widget _bannersTab() {
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ContentHero(
            section: ContentSection.banners,
            stats: [
              ContentStat('كل الإعلانات', '${banners.length}'),
              ContentStat(
                'تظهر هسه',
                '${banners.where((b) => BannerSchedule.stateOf(b) == BannerState.showing).length}',
              ),
            ],
            actionLabel: 'إضافة إعلان',
            onAction: () => _bannerDialog(),
          ),
          const SizedBox(height: 14),
          if (banners.isEmpty)
            _empty('لا توجد إعلانات')
          else
            ...banners.map(_bannerCard),
        ],
      ),
    );
  }

  Widget _bannerCard(Map<String, dynamic> row) {
    final image = _publicImage(row['image_path'] ?? row['image_url']);
    final state = BannerSchedule.stateOf(row);
    final on = state == BannerState.showing || state == BannerState.scheduled;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: LayoutBuilder(
          builder: (context, c) {
            final preview = Container(
              width: c.maxWidth >= 700 ? 320 : double.infinity,
              height: (c.maxWidth >= 700 ? 320 : c.maxWidth) * 220 / 1180,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: _banners$.soft,
                borderRadius: BorderRadius.circular(16),
              ),
              child: image.isEmpty
                  ? Icon(
                      Icons.campaign_rounded,
                      size: 34,
                      color: _banners$.accent,
                    )
                  : Image.network(
                      image,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) =>
                          const Icon(Icons.broken_image_outlined),
                    ),
            );
            final details = Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: c.maxWidth >= 700 ? 14 : 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${row['title'] ?? 'إعلان'}',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        ContentStatusPill(
                          switch (state) {
                            BannerState.showing => 'published',
                            BannerState.scheduled => 'review',
                            BannerState.ended => 'rejected',
                            BannerState.off => 'hidden',
                          },
                          label: switch (state) {
                            BannerState.showing => 'يطلع هسه',
                            BannerState.scheduled => 'ينتظر موعده',
                            BannerState.ended => 'منتهي',
                            BannerState.off => 'متوقف',
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    if ('${row['subtitle'] ?? ''}'.trim().isNotEmpty)
                      Text(
                        '${row['subtitle']}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    const SizedBox(height: 5),
                    Text(
                      '${BannerSchedule.fromRow(row).range} • الترتيب ${row['sort_order'] ?? 0}',
                      style: const TextStyle(color: BusinessBrand.muted),
                    ),
                    if (!on) ...[
                      const SizedBox(height: 8),
                      FilledButton.tonalIcon(
                        onPressed: () => _toggleBanner(row),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text(
                          state == BannerState.ended
                              ? 'شغّله من جديد'
                              : 'شغّل الإعلان',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
            final menu = PopupMenuButton<String>(
              onSelected: (value) async {
                if (value == 'edit') await _bannerDialog(existing: row);
                if (value == 'toggle') await _toggleBanner(row);
                if (value == 'delete') await _deleteBanner(row);
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'edit', child: Text('تعديل')),
                PopupMenuItem(
                  value: 'toggle',
                  child: Text(on ? 'إيقاف الإعلان' : 'تشغيل الإعلان'),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Text('حذف', style: TextStyle(color: Colors.red)),
                ),
              ],
            );
            if (c.maxWidth >= 700) {
              return Row(children: [preview, details, menu]);
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                preview,
                const SizedBox(height: 10),
                Row(children: [details, menu]),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _bannerDialog({Map<String, dynamic>? existing}) async {
    final title = TextEditingController(text: '${existing?['title'] ?? ''}');
    final subtitle = TextEditingController(
      text: '${existing?['subtitle'] ?? ''}',
    );
    final link = TextEditingController(text: '${existing?['link_url'] ?? ''}');
    final button = TextEditingController(
      text: '${existing?['button_text'] ?? ''}',
    );
    final order = TextEditingController(
      text: '${existing?['sort_order'] ?? 0}',
    );
    String placement = '${existing?['placement'] ?? 'store'}';
    bool active = existing?['active'] == null
        ? true
        : existing?['active'] == true;
    String status = '${existing?['status'] ?? 'active'}';
    String imagePath =
        '${existing?['image_path'] ?? existing?['image_url'] ?? ''}';
    bool uploading = false;
    var schedule = existing == null
        ? BannerSchedule(start: BannerSchedule.today())
        : BannerSchedule.fromRow(existing);

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text(existing == null ? 'إضافة إعلان' : 'تعديل الإعلان'),
          content: SizedBox(
            width: 600,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: title,
                    decoration: const InputDecoration(
                      labelText: 'عنوان الإعلان *',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: subtitle,
                    minLines: 2,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'النص الفرعي'),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: link,
                          decoration: const InputDecoration(
                            labelText: 'رابط الإعلان (اختياري)',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: button,
                          decoration: const InputDecoration(
                            labelText: 'نص الزر (اختياري)',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: placement,
                          decoration: const InputDecoration(
                            labelText: 'المكان',
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'store',
                              child: Text('واجهة المتجر'),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) setLocal(() => placement = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: order,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'الترتيب',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  BannerScheduleFields(
                    value: schedule,
                    onChanged: (v) => setLocal(() => schedule = v),
                  ),
                  const SizedBox(height: 6),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('الإعلان فعال'),
                    value: active,
                    onChanged: (v) => setLocal(() {
                      active = v;
                      status = v ? 'active' : 'inactive';
                    }),
                  ),
                  const SizedBox(height: 8),
                  if (imagePath.isNotEmpty) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: ColoredBox(
                        color: _banners$.soft,
                        child: AspectRatio(
                          aspectRatio: 1180 / 220,
                          child: Image.network(
                            _publicImage(imagePath),
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) =>
                                const Icon(Icons.broken_image_outlined),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'مقاس الصورة: عرض 1180 وارتفاع 220',
                          style: TextStyle(fontSize: 12.5),
                        ),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: uploading
                            ? null
                            : () async {
                                setLocal(() => uploading = true);
                                try {
                                  final path = await _pickAndUpload('banners');
                                  if (path != null) {
                                    setLocal(() => imagePath = path);
                                  }
                                } catch (e) {
                                  if (mounted) {
                                    _snack(
                                      '$e'.replaceFirst('Exception: ', ''),
                                    );
                                  }
                                } finally {
                                  setLocal(() => uploading = false);
                                }
                              },
                        icon: uploading
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.image_rounded),
                        label: Text(
                          uploading
                              ? 'جاري الرفع'
                              : imagePath.isEmpty
                                  ? 'رفع صورة'
                                  : 'تبديل الصورة',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: uploading
                  ? null
                  : () {
                      if (title.text.trim().isEmpty || imagePath.isEmpty) {
                        _snack('اكتب عنوان الإعلان وارفع صورته');
                        return;
                      }
                      if (active && schedule.problem() != null) {
                        _snack(schedule.problem()!);
                        return;
                      }
                      Navigator.pop(dialogContext, {
                        'title': title.text.trim(),
                        'subtitle': subtitle.text.trim(),
                        'image_path': imagePath,
                        'image_url': null,
                        'link_url': link.text.trim().isEmpty
                            ? null
                            : link.text.trim(),
                        'button_text': button.text.trim().isEmpty
                            ? null
                            : button.text.trim(),
                        'placement': placement,
                        'active': active,
                        'status': status,
                        'sort_order': int.tryParse(order.text) ?? 0,
                        ...schedule.toRow(),
                        'updated_at': DateTime.now().toUtc().toIso8601String(),
                      });
                    },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
    title.dispose();
    subtitle.dispose();
    link.dispose();
    button.dispose();
    order.dispose();
    if (result == null) return;
    try {
      if (existing == null) {
        await client.from('banners').insert({
          'id': _id('BN'),
          ...result,
          'created_at': DateTime.now().toUtc().toIso8601String(),
        });
      } else {
        await client
            .from('banners')
            .update(result)
            .eq('id', '${existing['id']}');
      }
      await load();
      _snack(existing == null ? 'تمت إضافة الإعلان' : 'تم تحديث الإعلان');
    } catch (e) {
      _snack('$e'.replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _toggleBanner(Map<String, dynamic> row) async {
    final state = BannerSchedule.stateOf(row);
    final turnOff =
        state == BannerState.showing || state == BannerState.scheduled;
    // Switching on a banner whose end day passed would change nothing in the
    // store, so ask for new days first.
    BannerSchedule? schedule;
    if (!turnOff && BannerSchedule.isPast(row)) {
      schedule = await askBannerSchedule(context);
      if (schedule == null) return;
    }
    try {
      await client
          .from('banners')
          .update({
            'active': !turnOff,
            'status': turnOff ? 'inactive' : 'active',
            if (schedule != null) ...schedule.toRow(),
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', '${row['id']}');
      await load();
      _snack(turnOff ? 'توقف الإعلان' : 'اشتغل الإعلان، حدّث المتجر حتى تشوفه');
    } catch (e) {
      _snack('$e'.replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _deleteBanner(Map<String, dynamic> row) async {
    final ok = await _confirm(
      'حذف الإعلان',
      'هل تريد حذف هذا الإعلان نهائياً؟',
    );
    if (!ok) return;
    try {
      await client.from('banners').delete().eq('id', '${row['id']}');
      await load();
      _snack('تم حذف الإعلان');
    } catch (e) {
      _snack('$e'.replaceFirst('Exception: ', ''));
    }
  }

  Widget _statusChip(String label, {required bool active}) =>
      ContentStatusPill(active ? 'published' : 'hidden', label: label);

  int _lowStockCount() => products.where((p) {
    final stock = num.tryParse('${p['stock'] ?? ''}');
    final limit = num.tryParse('${p['low_stock_limit'] ?? ''}') ?? 5;
    return stock != null && stock <= limit;
  }).length;

  Widget _empty(String text) => Card(
    child: Padding(
      padding: const EdgeInsets.all(26),
      child: Center(child: Text(text)),
    ),
  );

  Future<bool> _confirm(String title, String text) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(title),
            content: Text(text),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('تأكيد'),
              ),
            ],
          ),
        ) ??
        false;
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  String _typeLabel(dynamic value) => switch ('$value') {
    'booklet' => 'ملازم',
    'gift' => 'هدايا',
    'stationery' => 'قرطاسية',
    _ => '$value',
  };
}


class _ProductImageTile extends StatelessWidget {
  final String url;
  final bool isMain;
  final VoidCallback? onMakeMain;
  final VoidCallback onRemove;

  const _ProductImageTile({
    super.key,
    required this.url,
    required this.isMain,
    required this.onMakeMain,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 78,
      height: 78,
      child: Stack(
        children: [
          Positioned.fill(
            child: InkWell(
              onTap: onMakeMain,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isMain ? scheme.primary : scheme.outlineVariant,
                    width: isMain ? 2.5 : 1,
                  ),
                ),
                child: Image.network(
                  url,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      const Center(child: Icon(Icons.broken_image_outlined)),
                ),
              ),
            ),
          ),
          if (isMain)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 2),
                decoration: BoxDecoration(
                  color: scheme.primary,
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(12),
                  ),
                ),
                child: Text(
                  'الرئيسية',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: scheme.onPrimary,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          Positioned(
            top: 2,
            left: 2,
            child: Material(
              color: Colors.black54,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onRemove,
                child: const Padding(
                  padding: EdgeInsets.all(3),
                  child: Icon(Icons.close_rounded, size: 15, color: Colors.white),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
