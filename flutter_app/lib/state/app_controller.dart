import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import '../core/arabic_search.dart';
import '../core/device_store.dart';
import '../data/alin_repository.dart';
import '../models/teacher_course.dart';
import '../models/catalog.dart';

class AppController extends ChangeNotifier {
  final AlinRepository repository;
  final DeviceStore store;

  AppController({required this.repository, required this.store});

  BootstrapData? bootstrap;
  bool loading = true;
  String? error;
  String search = '';
  String selectedCategoryId = '';
  String selectedSubcategoryId = '';
  String sort = 'default';
  String? pendingCouponCode;
  String themeMode = 'light';
  String languageCode = 'ar';

  StudentModel? student;
  String? studentToken;
  bool studentVerifying = false;
  bool sessionReady = false;

  final List<CartItem> cart = [];

  /// Published teacher courses shown on the store home.
  List<TeacherCourse> courses = const [];
  final Set<String> favorites = {};
  final Set<String> readNotifications = {};
  DateTime? lastNotificationRefresh;
  DateTime? lastCatalogRefresh;

  Timer? _activityTimer;
  Timer? _notificationTimer;

  /// False while the app is in the background, so it stops downloading.
  bool appActive = true;

  String? _orderKeySignature;
  String? _orderKey;

  Future<void> initialize() async {
    try {
      try {
        await _restoreLocalState().timeout(const Duration(seconds: 3));
      } catch (_) {
        // A damaged/slow local session must not keep the app on the splash screen.
      }

      try {
        await Future.wait([
          refreshCatalog().timeout(const Duration(seconds: 8)),
          restoreStudent().timeout(const Duration(seconds: 6)),
        ]).timeout(const Duration(seconds: 9));
      } catch (_) {
        error ??= 'تعذر تحميل بعض البيانات حالياً. تحقق من الإنترنت وحاول التحديث.';
      }
    } finally {
      loading = false;
      notifyListeners();
      _activityTimer?.cancel();
      _activityTimer = Timer.periodic(const Duration(minutes: 5), (_) {
        if (appActive) touchStudent();
      });
      _notificationTimer?.cancel();
      _notificationTimer = Timer.periodic(const Duration(minutes: 3), (_) {
        if (appActive) refreshNotifications();
      });
    }
  }

  void disposeController() {
    _activityTimer?.cancel();
    _notificationTimer?.cancel();
  }

  Future<void> _restoreLocalState() async {
    themeMode = store.readThemeMode();
    languageCode = store.readLanguageCode();
    favorites
      ..clear()
      ..addAll(store.readFavorites());
    readNotifications
      ..clear()
      ..addAll(store.readReadNotifications());
    final saved = await store.readStudentSession();
    if (saved != null && saved['student'] is Map && '${saved['token'] ?? ''}'.isNotEmpty) {
      student = StudentModel.fromMap(Map<String, dynamic>.from(saved['student'] as Map));
      studentToken = '${saved['token']}';
    }
  }

  Future<void> refreshCatalog() async {
    // Courses load beside the catalog and never delay or block it.
    unawaited(repository.loadCourses().then((value) {
      courses = value;
      notifyListeners();
    }).catchError((_) {}));
    try {
      error = null;
      bootstrap = await repository.loadBootstrap();
      if (cart.isEmpty) {
        _restoreCartFromDisk();
      } else {
        await _syncCartWithCatalog();
      }
      lastNotificationRefresh = DateTime.now();
      lastCatalogRefresh = DateTime.now();
    } catch (e) {
      error = '$e'.replaceFirst('Exception: ', '');
    }
    notifyListeners();
  }

  Future<void> refreshNotifications() async {
    try {
      final fresh = await repository.loadBootstrap(includeReviews: false);
      if (bootstrap == null) {
        bootstrap = fresh;
      } else {
        bootstrap = BootstrapData(
          settings: bootstrap!.settings,
          categories: bootstrap!.categories,
          subcategories: bootstrap!.subcategories,
          items: bootstrap!.items,
          banners: bootstrap!.banners,
          notifications: fresh.notifications,
          reviews: bootstrap!.reviews,
          libraries: bootstrap!.libraries,
          deliveryAreas: bootstrap!.deliveryAreas,
          teacherNames: bootstrap!.teacherNames,
        );
      }
      lastNotificationRefresh = DateTime.now();
      notifyListeners();
    } catch (_) {}
  }

  int get unreadNotificationCount => (bootstrap?.notifications ?? const <NotificationModel>[])
      .where((n) => !readNotifications.contains(n.id))
      .length;

  Future<void> markAllNotificationsRead() async {
    final rows = bootstrap?.notifications ?? const <NotificationModel>[];
    readNotifications.addAll(rows.map((e) => e.id));
    await store.writeReadNotifications(readNotifications);
    notifyListeners();
  }

  Future<void> setThemeMode(String value) async {
    final next = value == 'dark' ? 'dark' : 'light';
    if (themeMode == next) return;
    themeMode = next;
    await store.writeThemeMode(next);
    notifyListeners();
  }

  Future<void> setLanguageCode(String value) async {
    final next = const {'ar', 'ku', 'en'}.contains(value) ? value : 'ar';
    if (languageCode == next) return;
    languageCode = next;
    await store.writeLanguageCode(next);
    notifyListeners();
  }

  String tr(String ar, {String? ku, String? en}) {
    if (languageCode == 'en' && en != null) return en;
    if (languageCode == 'ku' && ku != null) return ku;
    return ar;
  }

  void useCoupon(String code) {
    final clean = code.trim();
    if (clean.isEmpty) return;
    pendingCouponCode = clean;
    notifyListeners();
  }

  String? takePendingCoupon() {
    final code = pendingCouponCode;
    pendingCouponCode = null;
    return code;
  }

  List<StoreItem> get visibleItems {
    var rows = bootstrap?.items ?? const <StoreItem>[];
    if (selectedCategoryId == '__deals__') {
      rows = rows.where((e) => e.hasDiscount).toList();
    } else if (selectedCategoryId.isNotEmpty) {
      rows = rows.where((e) => e.categoryId == selectedCategoryId).toList();
    }
    if (selectedSubcategoryId.isNotEmpty) {
      if (selectedCategoryId == 'CAT-BOOKLETS' &&
          selectedSubcategoryId.startsWith('TSC-')) {
        final teacherId = selectedSubcategoryId.substring(4);
        rows = rows.where((e) => e.isBooklet && e.teacherId == teacherId).toList();
      } else {
        rows = rows.where((e) => e.subcategoryId == selectedSubcategoryId).toList();
      }
    }
    final q = normalizeArabicSearch(search);
    if (q.isNotEmpty) {
      final teachers = bootstrap?.teacherNames ?? const <String, String>{};
      rows = rows.where((e) {
        final text = normalizeArabicSearch([
          e.title,
          e.subtitle,
          e.subject,
          e.grade,
          e.category,
          teachers[e.teacherId] ?? '',
          e.description,
        ].join(' '));
        return q.split(' ').every(text.contains);
      }).toList();
    } else {
      rows = rows.toList();
    }
    if (sort == 'price_asc') rows.sort((a, b) => a.price.compareTo(b.price));
    if (sort == 'price_desc') rows.sort((a, b) => b.price.compareTo(a.price));
    if (sort == 'name') rows.sort((a, b) => a.title.compareTo(b.title));
    return rows;
  }

  List<SubcategoryModel> subcategoriesFor(String categoryId) =>
      (bootstrap?.subcategories ?? const <SubcategoryModel>[])
          .where((e) => e.parentCategoryId == categoryId)
          .toList();

  void selectCategory(String id) {
    selectedCategoryId = id;
    selectedSubcategoryId = '';
    notifyListeners();
  }

  void selectSubcategory(String id) {
    selectedSubcategoryId = id;
    notifyListeners();
  }

  void setSearch(String value) {
    search = value;
    notifyListeners();
  }

  void setSort(String value) {
    sort = value;
    notifyListeners();
  }

  String mediaUrl(String path) => repository.mediaUrl(path);

  bool isFavorite(StoreItem item) => favorites.contains('${item.kind}:${item.id}');

  Future<void> toggleFavorite(StoreItem item) async {
    final key = '${item.kind}:${item.id}';
    if (!favorites.add(key)) favorites.remove(key);
    await store.writeFavorites(favorites);
    notifyListeners();
  }

  List<StoreItem> get favoriteItems => (bootstrap?.items ?? const <StoreItem>[])
      .where((item) => favorites.contains('${item.kind}:${item.id}'))
      .toList();

  List<ProductReviewModel> reviewsFor(StoreItem item) =>
      (bootstrap?.reviews ?? const <ProductReviewModel>[])
          .where((review) => review.kind == item.reviewKind && review.itemId == item.id)
          .toList();

  double averageRating(StoreItem item) {
    final rows = reviewsFor(item);
    if (rows.isEmpty) return 0;
    return rows.fold<double>(0, (sum, review) => sum + review.rating) / rows.length;
  }

  List<StoreItem> relatedItems(StoreItem item, {int limit = 6}) {
    final candidates = <_RelatedCandidate>[];
    for (final candidate in bootstrap?.items ?? const <StoreItem>[]) {
      if (candidate.id == item.id && candidate.kind == item.kind) continue;
      var score = 0;
      if (item.subject.isNotEmpty && candidate.subject == item.subject) score += 5;
      if (item.grade.isNotEmpty && candidate.grade == item.grade) score += 4;
      if (item.teacherId.isNotEmpty && candidate.teacherId == item.teacherId) score += 3;
      if (item.category.isNotEmpty && candidate.category == item.category) score += 2;
      if (score > 0) candidates.add(_RelatedCandidate(candidate, score));
    }
    candidates.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      return a.item.title.compareTo(b.item.title);
    });
    return candidates.take(limit).map((row) => row.item).toList();
  }

  Future<String> submitReview({
    required StoreItem item,
    required String contact,
    required int rating,
    required String comment,
  }) async {
    final deviceId = store.deviceId();
    final result = await repository.submitReview(
      kind: item.reviewKind,
      itemId: item.id,
      contact: contact,
      rating: rating,
      comment: comment,
      deviceId: deviceId,
      studentToken: studentToken,
      studentDevice: studentToken == null ? null : deviceId,
    );
    await refreshCatalog();
    return '${result['message'] ?? 'تم نشر تقييمك مباشرة.'}';
  }

  Future<Map<String, dynamic>> quoteCart({String? couponCode}) {
    final deviceId = store.deviceId();
    return repository.quoteCart(
      cart: cart,
      deviceId: deviceId,
      couponCode: couponCode,
      studentToken: studentToken,
      studentDevice: studentToken == null ? null : deviceId,
    );
  }

  void _restoreCartFromDisk() {
    if (cart.isNotEmpty) return;
    final items = bootstrap?.items ?? const <StoreItem>[];
    for (final raw in store.readCart()) {
      final id = '${raw['id'] ?? ''}';
      final kind = '${raw['kind'] ?? ''}';
      final item = items.where((e) => e.id == id && e.kind == kind).firstOrNull;
      if (item == null) continue;
      final variantId = '${raw['variant_id'] ?? ''}';
      VariantModel? variant;
      if (variantId.isNotEmpty) {
        variant = item.variants.where((v) => v.id == variantId).firstOrNull;
      }
      cart.add(CartItem(
        item: item,
        qty: max(1, int.tryParse('${raw['qty'] ?? 1}') ?? 1),
        purchaseType: '${raw['purchase_type'] ?? 'unit'}' == 'pack' ? 'pack' : 'unit',
        variant: variant,
      ));
    }
  }

  /// Most of this line the store can sell (stock and the 50 per line limit).
  int maxQtyFor(StoreItem item, String purchaseType, VariantModel? variant) =>
      cartLineLimit(item, purchaseType, variant);

  /// Items in the cart follow the latest prices and stock after a refresh.
  Future<void> _syncCartWithCatalog() async {
    final items = bootstrap?.items ?? const <StoreItem>[];
    final next = <CartItem>[];
    for (final line in cart) {
      final item = items.where((e) => e.id == line.item.id && e.kind == line.item.kind).firstOrNull;
      if (item == null) continue;
      VariantModel? variant;
      if (line.variant != null) {
        variant = item.variants.where((v) => v.id == line.variant!.id).firstOrNull;
        if (variant == null) continue;
      }
      final limit = maxQtyFor(item, line.purchaseType, variant);
      if (limit <= 0) continue;
      next.add(CartItem(item: item, qty: min(line.qty, limit), purchaseType: line.purchaseType, variant: variant));
    }
    cart
      ..clear()
      ..addAll(next);
    await _saveCart();
  }

  /// Changes whenever the cart contents change; used to drop an old discount.
  String get cartSignature => cart.map((e) => '${e.item.kind}:${e.item.id}:${e.variant?.id ?? ''}:${e.purchaseType}:${e.qty}').join('|');

  Future<void> _saveCart() => store.writeCart(cart.map((e) => e.toLocalMap()).toList());

  Future<void> addToCart(StoreItem item, {String purchaseType = 'unit', VariantModel? variant}) async {
    if (item.hasVariants && variant == null) throw Exception('اختر التصميم أولاً');
    final index = cart.indexWhere((e) =>
        e.item.id == item.id &&
        e.item.kind == item.kind &&
        e.purchaseType == purchaseType &&
        e.variant?.id == variant?.id);
    final limit = maxQtyFor(item, purchaseType, variant);
    final current = index >= 0 ? cart[index].qty : 0;
    if (limit <= 0) throw Exception('هذا المنتج نفد من المخزون');
    if (current + 1 > limit) throw Exception('الكمية المتوفرة $limit فقط');
    if (index >= 0) {
      cart[index] = cart[index].copyWith(qty: current + 1);
    } else {
      cart.add(CartItem(item: item, purchaseType: purchaseType, variant: variant));
    }
    await _saveCart();
    notifyListeners();
  }

  /// Returns false when the wanted amount is more than the store has.
  Future<bool> setCartQty(int index, int qty) async {
    if (index < 0 || index >= cart.length) return true;
    var allowed = true;
    if (qty <= 0) {
      cart.removeAt(index);
    } else {
      final line = cart[index];
      final limit = max(1, maxQtyFor(line.item, line.purchaseType, line.variant));
      allowed = qty <= limit;
      cart[index] = line.copyWith(qty: min(limit, qty));
    }
    await _saveCart();
    notifyListeners();
    return allowed;
  }

  Future<void> clearCart() async {
    cart.clear();
    await _saveCart();
    notifyListeners();
  }

  int get cartCount => cart.fold(0, (sum, e) => sum + e.qty);
  num get cartTotal => cart.fold<num>(0, (sum, e) => sum + e.total);

  /// Least amount for an order of stationery and gifts alone (0 = no limit).
  num get minProductOrder =>
      num.tryParse('${bootstrap?.settings['min_product_order'] ?? ''}'.replaceAll(',', '').trim()) ?? 0;

  /// What the cart still needs before it can be ordered; 0 when it is fine.
  /// A booklet or a book in the cart lifts the limit.
  num get productOrderShortfall {
    final min = minProductOrder;
    if (min <= 0 || cart.isEmpty) return 0;
    if (cart.any((e) => e.item.isBooklet || e.item.reviewKind == 'book')) return 0;
    final sum = cartTotal;
    return sum >= min ? 0 : min - sum;
  }

  Future<void> registerStudent({required String name, required String phone, required String pin}) async {
    final result = await repository.studentRegister(
      name: name,
      phone: phone,
      pin: pin,
      deviceId: store.deviceId(),
    );
    await _applyStudentResult(result);
  }

  Future<void> loginStudent({required String phone, required String pin}) async {
    final result = await repository.studentLogin(
      phone: phone,
      pin: pin,
      deviceId: store.deviceId(),
    );
    await _applyStudentResult(result);
  }

  Future<void> _applyStudentResult(Map<String, dynamic> result) async {
    final rawStudent = result['student'];
    final rawToken = '${result['token'] ?? ''}';
    if (rawStudent is! Map || rawToken.isEmpty) throw Exception('بيانات الجلسة غير مكتملة');
    student = StudentModel.fromMap(Map<String, dynamic>.from(rawStudent));
    studentToken = rawToken;
    await store.writeStudentSession({'student': student!.toMap(), 'token': rawToken});
    notifyListeners();
  }

  Future<void> restoreStudent() async {
    sessionReady = true;
    if (student == null || studentToken == null || studentToken!.isEmpty) {
      notifyListeners();
      return;
    }
    studentVerifying = true;
    notifyListeners();
    try {
      final verified = await repository.studentProfile(token: studentToken!, deviceId: store.deviceId());
      if (verified == null) {
        student = null;
        studentToken = null;
        await store.writeStudentSession(null);
      } else {
        student = verified;
        await store.writeStudentSession({'student': verified.toMap(), 'token': studentToken});
      }
    } catch (_) {
      // Keep the locally stored identity on temporary connectivity/startup errors.
    } finally {
      studentVerifying = false;
      notifyListeners();
    }
  }

  Future<void> logoutStudent() async {
    final token = studentToken;
    student = null;
    studentToken = null;
    await store.writeStudentSession(null);
    notifyListeners();
    if (token != null && token.isNotEmpty) {
      try {
        await repository.studentLogout(token: token, deviceId: store.deviceId());
      } catch (_) {}
    }
  }

  Future<String> deleteStudentAccount({required String pin}) async {
    final token = studentToken;
    if (token == null || token.isEmpty || student == null) {
      throw Exception('سجل الدخول أولاً');
    }
    final result = await repository.studentDeleteAccount(
      token: token,
      deviceId: store.deviceId(),
      pin: pin,
    );
    if (result['ok'] != true) {
      throw Exception('${result['message'] ?? 'تعذر حذف الحساب حالياً'}');
    }
    student = null;
    studentToken = null;
    pendingCouponCode = null;
    favorites.clear();
    readNotifications.clear();
    cart.clear();
    await Future.wait([
      _saveCart(),
      store.writeStudentSession(null),
      store.writeFavorites(favorites),
      store.writeReadNotifications(readNotifications),
    ]);
    notifyListeners();
    return '${result['message'] ?? 'تم حذف الحساب'}';
  }

  Future<List<Map<String, dynamic>>> loadStudentOrders() async {
    if (studentToken == null) return [];
    return repository.studentOrders(token: studentToken!, deviceId: store.deviceId());
  }

  Future<void> touchStudent() async {
    if (studentToken == null) return;
    try {
      await repository.touchStudent(token: studentToken!, deviceId: store.deviceId());
    } catch (_) {}
  }

  Future<dynamic> trackOrder(String code) => repository.trackOrder(code);

  Future<Map<String, dynamic>> placeOrder({
    required String name,
    required String phone,
    required String notes,
    required Map<String, dynamic> fulfillment,
    String? couponCode,
  }) async {
    if (cart.isEmpty) throw Exception('السلة فارغة');
    // Same order sent again (e.g. after a timeout) keeps the same key, so the
    // server returns the first order instead of creating a duplicate.
    final signature = jsonEncode({
      'cart': cartSignature,
      'name': (student?.name ?? name).trim(),
      'phone': (student?.phone ?? phone).trim(),
      'notes': notes.trim(),
      'fulfillment': fulfillment,
      'coupon': (couponCode ?? '').trim().toLowerCase(),
    });
    if (_orderKey == null || _orderKeySignature != signature) {
      _orderKey = _requestKey();
      _orderKeySignature = signature;
    }
    final requestKey = _orderKey!;
    final result = await repository.createOrder(
      cart: cart,
      name: student?.name ?? name,
      phone: student?.phone ?? phone,
      notes: notes,
      fulfillment: fulfillment,
      requestKey: requestKey,
      deviceId: store.deviceId(),
      couponCode: couponCode,
      studentToken: studentToken,
      studentDevice: studentToken == null ? null : store.deviceId(),
    );
    _orderKey = null;
    _orderKeySignature = null;
    await touchStudent();
    return result;
  }

  String _requestKey() {
    final random = Random.secure();
    final hex = List.generate(32, (_) => random.nextInt(16).toRadixString(16)).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-4${hex.substring(13, 16)}-a${hex.substring(17, 20)}-${hex.substring(20)}';
  }
}

class _RelatedCandidate {
  final StoreItem item;
  final int score;
  const _RelatedCandidate(this.item, this.score);
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
