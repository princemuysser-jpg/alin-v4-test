import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_scope.dart';
import '../core/location_pick.dart';
import '../core/alin_config.dart';
import '../core/alin_theme.dart';
import '../models/catalog.dart';
import '../state/app_controller.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  static const MethodChannel _nativeLocationChannel = MethodChannel('com.alin.platform/native_location');
  final name = TextEditingController();
  final phone = TextEditingController();
  final notes = TextEditingController();
  final coupon = TextEditingController();
  final landmark = TextEditingController();
  String fulfillmentType = 'pickup';
  LibraryModel? library;
  DeliveryAreaModel? area;
  _DeliveryLocation? deliveryPosition;
  bool locationBusy = false;
  String? locationError;
  Map<String, dynamic>? cartQuote;
  String? quotedCoupon;
  bool couponFromCart = false;
  bool quoteBusy = false;
  bool quoteRequested = false;
  bool busy = false;
  String? error;

  bool _requiresHomeDelivery(AppController c) =>
      c.cart.any((line) => line.item.isProduct || line.item.isCourierOnlyBooklet);

  bool _hasCourierOnlyBooklet(AppController c) =>
      c.cart.any((line) => line.item.isCourierOnlyBooklet);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = AppScope.of(context);
    final student = scope.student;
    if (student != null) {
      if (name.text.isEmpty) name.text = student.name;
      if (phone.text.isEmpty) phone.text = student.phone;
    }
    if (coupon.text.isEmpty) {
      final pending = scope.takePendingCoupon();
      if (pending != null && pending.isNotEmpty) {
        coupon.text = pending;
        couponFromCart = true;
      }
    }
    if (_requiresHomeDelivery(scope) && fulfillmentType == 'pickup') {
      fulfillmentType = 'home_delivery';
      library = null;
    }
    if (!quoteRequested && couponFromCart) {
      quoteRequested = true;
      Future.microtask(_loadQuote);
    }
  }

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    notes.dispose();
    coupon.dispose();
    landmark.dispose();
    super.dispose();
  }

  /// Asks the server for the real total (and discount, if a code is written).
  Future<bool> _loadQuote() async {
    final code = coupon.text.trim();
    if (mounted) setState(() => quoteBusy = true);
    try {
      final result = await AppScope.of(context).quoteCart(couponCode: code);
      if (!mounted) return false;
      setState(() {
        cartQuote = result;
        quotedCoupon = code;
        error = null;
      });
      return true;
    } catch (e) {
      if (!mounted) return false;
      setState(() {
        cartQuote = null;
        quotedCoupon = null;
        // Let the student fix or remove a code that no longer works.
        couponFromCart = false;
        error = '$e'.replaceFirst('Exception: ', '');
      });
      return false;
    } finally {
      if (mounted) setState(() => quoteBusy = false);
    }
  }

  void _couponChanged(String _) {
    setState(() {
      cartQuote = null;
      quotedCoupon = null;
      error = null;
    });
  }

  num _quoteNumber(String key, num fallback) {
    final value = cartQuote?[key];
    if (value is num) return value;
    return num.tryParse('$value') ?? fallback;
  }

  Future<Position?> _tryCurrentPosition(LocationSettings settings) async {
    try {
      return await Geolocator.getCurrentPosition(locationSettings: settings)
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      return null;
    }
  }

  /// Asks every location source at once and keeps the most accurate answer.
  /// Stops early once one is precise enough; otherwise waits up to
  /// [_locationWindow] and returns the best answer received.
  Future<_DeliveryLocation?> _raceFreshLocation() async {
    final sources = <Future<_DeliveryLocation?>>[
      _guard(_tryGoogleFusedLocation),
      _guard(_tryNativeQuickLocation),
      _guard(() async {
        final position = await _tryCurrentPosition(const LocationSettings(accuracy: LocationAccuracy.best));
        return position == null ? null : _DeliveryLocation.fromPosition(position);
      }),
      _guard(_tryHiddenWebLocation),
    ];
    return pickBestLocation(sources, window: _locationWindow, hardLimit: const Duration(seconds: 25));
  }

  Future<_DeliveryLocation?> _guard(Future<_DeliveryLocation?> Function() run) async {
    try {
      return await run();
    } catch (_) {
      return null;
    }
  }

  bool _usableCachedPosition(Position position) {
    final age = DateTime.now().difference(position.timestamp);
    return age <= const Duration(seconds: 30) && position.accuracy > 0 && position.accuracy <= preciseLocationMeters;
  }

  Future<_DeliveryLocation?> _tryGoogleFusedLocation() async {
    if (defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      final raw = await _nativeLocationChannel.invokeMethod<dynamic>('getGoogleFusedLocation');
      if (raw is! Map) return null;
      final latitude = num.tryParse('${raw['latitude']}')?.toDouble();
      final longitude = num.tryParse('${raw['longitude']}')?.toDouble();
      final accuracy = num.tryParse('${raw['accuracy']}')?.toDouble() ?? 0;
      if (latitude == null || longitude == null) return null;
      if (latitude < -90 || latitude > 90 || longitude < -180 || longitude > 180) return null;
      return _DeliveryLocation(latitude: latitude, longitude: longitude, accuracy: accuracy);
    } catch (_) { return null; }
  }

  Future<_DeliveryLocation?> _tryNativeQuickLocation() async {
    if (defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      final raw = await _nativeLocationChannel.invokeMethod<dynamic>('getQuickLocation');
      if (raw is! Map) return null;
      final latitude = num.tryParse('${raw['latitude']}')?.toDouble();
      final longitude = num.tryParse('${raw['longitude']}')?.toDouble();
      final accuracy = num.tryParse('${raw['accuracy']}')?.toDouble() ?? 0;
      if (latitude == null || longitude == null) return null;
      if (latitude < -90 || latitude > 90 || longitude < -180 || longitude > 180) return null;
      return _DeliveryLocation(latitude: latitude, longitude: longitude, accuracy: accuracy);
    } catch (_) { return null; }
  }

  Future<_DeliveryLocation?> _tryHiddenWebLocation() async {
    if (defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      final raw = await _nativeLocationChannel.invokeMethod<dynamic>('getWebLocation');
      if (raw is! Map) return null;
      final latitude = num.tryParse('${raw['latitude']}')?.toDouble();
      final longitude = num.tryParse('${raw['longitude']}')?.toDouble();
      final accuracy = num.tryParse('${raw['accuracy']}')?.toDouble() ?? 0;
      if (latitude == null || longitude == null) return null;
      if (latitude < -90 || latitude > 90 || longitude < -180 || longitude > 180) return null;
      return _DeliveryLocation(latitude: latitude, longitude: longitude, accuracy: accuracy);
    } catch (_) { return null; }
  }

  Future<String> _locationDiagnostics() async {
    if (defaultTargetPlatform != TargetPlatform.android) return '';
    try {
      final raw = await _nativeLocationChannel.invokeMethod<dynamic>('getLocationDiagnostics');
      if (raw is! Map) return '';
      final fine = raw['fine'];
      final coarse = raw['coarse'];
      final gms = raw['gms'];
      final googleAccuracy = raw['google_accuracy'];
      final locationEnabled = raw['location_enabled'];
      final providers = '${raw['providers'] ?? ''}';
      return 'FINE=$fine COARSE=$coarse GMS=$gms ACC=$googleAccuracy LOC=$locationEnabled ${providers.isEmpty ? '' : 'PROV=$providers'}'.trim();
    } catch (_) { return ''; }
  }

  Future<void> captureLocation() async {
    if (locationBusy) return;
    setState(() { locationBusy = true; locationError = null; });
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        if (!mounted) return;
        setState(() => locationError = 'خدمة الموقع غير مفعلة. تقدر تكمل الطلب بدونها بإدخال عنوان التوصيل أو أقرب نقطة دالة.');
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        if (!mounted) return;
        setState(() => locationError = 'لم تسمح باستخدام الموقع. تقدر تكمل الطلب بإدخال عنوان التوصيل أو أقرب نقطة دالة.');
        return;
      }
      if (permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        setState(() => locationError = 'صلاحية الموقع غير مفعلة. تقدر تكمل الطلب بدونها بإدخال عنوان التوصيل أو أقرب نقطة دالة.');
        return;
      }

      _DeliveryLocation? selected;
      try {
        final cached = await Geolocator.getLastKnownPosition();
        if (cached != null && _usableCachedPosition(cached)) selected = _DeliveryLocation.fromPosition(cached);
      } catch (_) {}
      selected ??= await _raceFreshLocation();
      if (selected == null) {
        final diagnostic = await _locationDiagnostics();
        if (diagnostic.isNotEmpty) debugPrint('location diagnostics: $diagnostic');
        throw Exception('تعذر تحديد موقعك. تقدر تكمل الطلب بدون الموقع بإدخال عنوان التوصيل أو أقرب نقطة دالة.');
      }
      if (!mounted) return;
      setState(() { deliveryPosition = selected; locationError = null; });
    } catch (e) {
      if (!mounted) return;
      final raw = '$e'.replaceFirst('Exception: ', '');
      setState(() => locationError = raw.isEmpty ? 'تعذر تحديد الموقع. تقدر تكمل الطلب بإدخال عنوان التوصيل أو أقرب نقطة دالة.' : raw);
    } finally {
      if (mounted) setState(() => locationBusy = false);
    }
  }

  Future<void> submit() async {
    final c = AppScope.of(context);
    final customerName = c.student?.name ?? name.text.trim();
    final customerPhone = c.student?.phone ?? phone.text.trim();
    if (customerName.length < 2) return _setError('اكتب اسم الطالب بصورة صحيحة');
    if (!RegExp(r'^\+?[0-9٠-٩]{7,15}$').hasMatch(customerPhone.replaceAll(' ', ''))) return _setError('اكتب رقم هاتف صحيح');

    final requiresHomeDelivery = _requiresHomeDelivery(c);
    if (requiresHomeDelivery && fulfillmentType == 'pickup') {
      fulfillmentType = 'home_delivery';
      library = null;
    }

    Map<String, dynamic> fulfillment;
    if (fulfillmentType == 'pickup') {
      if (library == null) return _setError('اختر مكتبة الاستلام');
      fulfillment = {
        'fulfillment_type': 'pickup',
        'library_id': library!.id,
        'pickup_library_id': library!.id,
        'library_name': library!.name,
        'pickup_library_name': library!.name,
      };
    } else {
      if (area == null) return _setError('اختر منطقة التوصيل');
      final deliveryLandmark = landmark.text.trim();
      if (deliveryPosition == null && deliveryLandmark.length < 3) {
        return _setError('اكتب عنوان التوصيل أو أقرب نقطة دالة، أو استخدم تحديد الموقع الاختياري.');
      }
      if (deliveryPosition != null && deliveryPosition!.isRough && deliveryLandmark.length < 3) {
        return _setError('موقعك تقريبي وممكن المندوب ما يوصلك. اكتب أقرب نقطة دالة حتى نكمل الطلب.');
      }
      fulfillment = {
        'fulfillment_type': 'home_delivery',
        'delivery_area': area!.name,
        'delivery_landmark': deliveryLandmark,
      };
      if (deliveryPosition != null) {
        fulfillment.addAll({
          'delivery_latitude': deliveryPosition!.latitude,
          'delivery_longitude': deliveryPosition!.longitude,
          'delivery_location_accuracy': deliveryPosition!.accuracy.round(),
        });
      }
    }

    setState(() { busy = true; error = null; });
    // Always take the total from the server before sending, so the amount the
    // student sees matches the order. A wrong discount code stops here.
    final quoted = await _loadQuote();
    if (!mounted) return;
    if (!quoted && coupon.text.trim().isNotEmpty) {
      setState(() => busy = false);
      return;
    }
    if (!quoted) setState(() => error = null);
    final submittedCartTotal = _quoteNumber('total', c.cartTotal);
    final submittedDeliveryFee = fulfillmentType == 'home_delivery' ? (area?.deliveryFee ?? 0) : 0;
    final submittedFinalTotal = submittedCartTotal + submittedDeliveryFee;

    try {
      final result = await c.placeOrder(
        name: customerName,
        phone: customerPhone,
        notes: notes.text,
        fulfillment: fulfillment,
        couponCode: coupon.text,
      );
      if (!mounted) return;
      final number = '${result['order_number'] ?? result['order_id'] ?? 'تم إنشاء الطلب'}';
      final confirmed = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => PopScope(
          canPop: false,
          child: AlertDialog(
            icon: const Icon(Icons.check_circle, color: Colors.green, size: 54),
            title: const Text('تم إرسال طلبك'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('احتفظ برقم الطلب حتى تگدر تتابعه.'),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Theme.of(dialogContext).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(child: SelectableText(number, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: AlinTheme.navy))),
                      const SizedBox(width: 6),
                      IconButton(
                        tooltip: 'نسخ رقم الطلب',
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: number));
                          if (!dialogContext.mounted) return;
                          ScaffoldMessenger.of(dialogContext).showSnackBar(const SnackBar(content: Text('تم نسخ رقم الطلب')));
                        },
                        icon: const Icon(Icons.copy_rounded),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: Theme.of(dialogContext).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Expanded(child: Text('إجمالي الطلب', style: TextStyle(fontWeight: FontWeight.w800))),
                      Text(
                        '${groupedNumber(submittedFinalTotal)} ${AlinConfig.currency}',
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: AlinTheme.navy),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('تم'))],
          ),
        ),
      );
      if (!mounted || confirmed != true) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
      await c.clearCart();
    } catch (e) {
      _setError('$e'.replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _setError(String value) {
    if (!mounted) return;
    setState(() => error = value);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final data = c.bootstrap;
    final tablet = MediaQuery.sizeOf(context).shortestSide >= 600;
    final requiresHomeDelivery = _requiresHomeDelivery(c);
    final hasCourierOnlyBooklet = _hasCourierOnlyBooklet(c);
    if (data == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    return Scaffold(
      appBar: AppBar(title: const Text('تأكيد الطلب')),
      body: ListView(
        padding: EdgeInsets.all(tablet ? 28 : 16),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Section(
                    title: 'البيانات',
                    child: Column(
                      children: [
                        TextField(controller: name, readOnly: c.student != null, decoration: const InputDecoration(labelText: 'الاسم *')),
                        const SizedBox(height: 12),
                        TextField(controller: phone, readOnly: c.student != null, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'رقم الهاتف *')),
                        if (c.student != null) ...[
                          const SizedBox(height: 8),
                          Text('الطلب مربوط بحساب ${c.student!.name}', style: const TextStyle(color: Colors.green, fontSize: 12, fontWeight: FontWeight.w700)),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _Section(
                    title: 'طريقة الاستلام',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (requiresHomeDelivery && !hasCourierOnlyBooklet)
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.delivery_dining),
                                SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'الكتب والقرطاسية والهدايا متاحة بالتوصيل فقط.',
                                    style: TextStyle(fontWeight: FontWeight.w800),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else if (!requiresHomeDelivery)
                          SegmentedButton<String>(
                            segments: const [
                              ButtonSegment(value: 'pickup', icon: Icon(Icons.store_mall_directory_outlined), label: Text('استلام من مكتبة')),
                              ButtonSegment(value: 'home_delivery', icon: Icon(Icons.delivery_dining), label: Text('توصيل')),
                            ],
                            selected: {fulfillmentType},
                            onSelectionChanged: busy ? null : (value) {
                              final next = value.first;
                              setState(() {
                                fulfillmentType = next;
                                if (next == 'pickup') locationError = null;
                              });
                            },
                          ),
                        const SizedBox(height: 14),
                        if (!requiresHomeDelivery && fulfillmentType == 'pickup')
                          DropdownButtonFormField<LibraryModel>(
                            initialValue: library,
                            decoration: const InputDecoration(labelText: 'اختر المكتبة'),
                            items: data.libraries
                                .where((e) => e.isOpen)
                                .map((e) => DropdownMenuItem(value: e, child: Text('${e.name}${e.area.isEmpty ? '' : ' — ${e.area}'}', overflow: TextOverflow.ellipsis)))
                                .toList(),
                            onChanged: busy ? null : (value) => setState(() => library = value),
                          )
                        else ...[
                          DropdownButtonFormField<DeliveryAreaModel>(
                            initialValue: area,
                            decoration: const InputDecoration(labelText: 'منطقة التوصيل *'),
                            items: data.deliveryAreas.map((e) => DropdownMenuItem(value: e, child: Text(e.deliveryFee > 0 ? '${e.name} — ${groupedNumber(e.deliveryFee)} د.ع' : e.name))).toList(),
                            onChanged: busy ? null : (value) => setState(() => area = value),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'تحديد الموقع اختياري. تقدر تكمل الطلب بدون تشغيل خدمات الموقع بإدخال عنوان التوصيل أو أقرب نقطة دالة.',
                            style: TextStyle(color: AlinTheme.muted, fontSize: 12, fontWeight: FontWeight.w700, height: 1.5),
                          ),
                          const SizedBox(height: 10),
                          FilledButton.tonalIcon(
                            onPressed: busy || locationBusy ? null : captureLocation,
                            icon: locationBusy
                                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                : Icon(deliveryPosition == null ? Icons.my_location_rounded : Icons.location_on_rounded),
                            label: Text(locationBusy ? 'جاري تحديد موقعك...' : (deliveryPosition == null ? 'تحديد موقعي (اختياري)' : 'تحديث الموقع')),
                          ),
                          if (deliveryPosition != null) ...[
                            const SizedBox(height: 8),
                            _LocationResult(
                              location: deliveryPosition!,
                              onOpenMap: () => launchUrl(
                                Uri.parse(deliveryPosition!.mapUrl),
                                mode: LaunchMode.externalApplication,
                              ),
                            ),
                          ],
                          if (locationError != null) ...[
                            const SizedBox(height: 8),
                            Text(locationError!, style: TextStyle(color: Colors.orange.shade900, fontWeight: FontWeight.w700)),
                          ],
                          const SizedBox(height: 12),
                          TextField(
                            controller: landmark,
                            maxLength: 300,
                            decoration: InputDecoration(
                              labelText: 'عنوان التوصيل / أقرب نقطة دالة',
                              helperText: deliveryPosition?.isRough == true
                                  ? 'مطلوب لأن موقعك تقريبي.'
                                  : 'مطلوب إذا ما استخدمت تحديد الموقع.',
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _Section(
                    title: 'إضافات',
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: coupon,
                                readOnly: couponFromCart || busy,
                                onChanged: _couponChanged,
                                textCapitalization: TextCapitalization.characters,
                                decoration: const InputDecoration(labelText: 'كود الخصم — اختياري'),
                              ),
                            ),
                            if (!couponFromCart) ...[
                              const SizedBox(width: 8),
                              FilledButton.tonal(
                                onPressed: busy || quoteBusy || coupon.text.trim().isEmpty ? null : _loadQuote,
                                child: quoteBusy
                                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                    : const Text('تطبيق'),
                              ),
                            ],
                          ],
                        ),
                        if (coupon.text.trim().isNotEmpty && quotedCoupon == coupon.text.trim() && _quoteNumber('discount', 0) > 0) ...[
                          const SizedBox(height: 7),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Text(
                              couponFromCart ? 'تم تطبيق الكود من السلة.' : 'تم تطبيق كود الخصم.',
                              style: const TextStyle(color: Colors.green, fontSize: 12, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        TextField(controller: notes, maxLines: 3, maxLength: 1000, decoration: const InputDecoration(labelText: 'ملاحظات الطلب — اختياري')),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Builder(
                    builder: (context) {
                      final subtotal = _quoteNumber('subtotal', c.cartTotal);
                      final discount = _quoteNumber('discount', 0);
                      final afterDiscount = _quoteNumber('total', c.cartTotal);
                      final deliveryFee = fulfillmentType == 'home_delivery' ? (area?.deliveryFee ?? 0) : 0;
                      final finalTotal = afterDiscount + deliveryFee;
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            children: [
                              if (discount > 0) ...[
                                _CheckoutPriceLine(title: 'قبل الخصم', value: subtotal),
                                _CheckoutPriceLine(title: 'الخصم', value: -discount, green: true),
                                if (deliveryFee > 0) _CheckoutPriceLine(title: 'التوصيل', value: deliveryFee),
                                const Divider(),
                              ],
                              Row(
                                children: [
                                  Expanded(child: Text(discount > 0 ? 'الإجمالي بعد الخصم' : (deliveryFee > 0 ? 'الإجمالي مع التوصيل' : 'إجمالي السلة'), style: const TextStyle(fontWeight: FontWeight.w800))),
                                  Text('${groupedNumber(finalTotal)} ${AlinConfig.currency}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: AlinTheme.navy)),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.red.shade100)),
                      child: Text(error!, style: TextStyle(color: Colors.red.shade800, fontWeight: FontWeight.w700)),
                    ),
                  ],
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: busy ? null : submit,
                    icon: busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.check_circle_outline),
                    label: Text(busy ? 'جارٍ إرسال الطلب...' : 'تأكيد الطلب'),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

const _locationWindow = Duration(seconds: 12);

class _DeliveryLocation implements LocationFix {
  @override
  final double latitude;
  @override
  final double longitude;
  @override
  final double accuracy;
  const _DeliveryLocation({required this.latitude, required this.longitude, required this.accuracy});

  bool get isRough => isRoughLocation(accuracy);
  String get mapUrl => 'https://www.google.com/maps?q=${latitude.toStringAsFixed(7)},${longitude.toStringAsFixed(7)}';

  factory _DeliveryLocation.fromPosition(Position position) => _DeliveryLocation(
        latitude: position.latitude,
        longitude: position.longitude,
        accuracy: position.accuracy,
      );
}

class _CheckoutPriceLine extends StatelessWidget {
  final String title;
  final num value;
  final bool green;
  const _CheckoutPriceLine({required this.title, required this.value, this.green = false});

  @override
  Widget build(BuildContext context) {
    final prefix = value < 0 ? '- ' : '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        children: [
          Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700))),
          Text('$prefix${groupedNumber(value.abs())} ${AlinConfig.currency}', style: TextStyle(fontWeight: FontWeight.w900, color: green ? Colors.green.shade700 : null)),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final Widget child;
  const _Section({required this.title, required this.child});
  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
            const SizedBox(height: 14),
            child,
          ]),
        ),
      );
}

class _LocationResult extends StatelessWidget {
  final _DeliveryLocation location;
  final VoidCallback onOpenMap;
  const _LocationResult({required this.location, required this.onOpenMap});

  @override
  Widget build(BuildContext context) {
    final rough = location.isRough;
    final color = rough ? Colors.orange.shade900 : Colors.green.shade800;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: (rough ? Colors.orange : Colors.green).withValues(alpha: .08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Icon(rough ? Icons.warning_amber_rounded : Icons.check_circle_rounded, color: color, size: 20),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                rough ? 'موقعك تقريبي (${locationAccuracyText(location.accuracy)})' : 'تم تحديد موقعك (${locationAccuracyText(location.accuracy)})',
                style: TextStyle(color: color, fontWeight: FontWeight.w900),
              ),
            ),
          ]),
          if (rough) ...[
            const SizedBox(height: 6),
            Text(
              'اطلع لمكان مفتوح وشغّل «الموقع الدقيق» واضغط «تحديث الموقع»، أو اكتب أقرب نقطة دالة بالأسفل.',
              style: TextStyle(color: color, fontSize: 12.5, fontWeight: FontWeight.w700, height: 1.5),
            ),
          ],
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: onOpenMap,
            icon: const Icon(Icons.map_outlined),
            label: const Text('شوف موقعي على الخريطة'),
          ),
        ],
      ),
    );
  }
}
