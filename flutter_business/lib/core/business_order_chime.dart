import '../core/business_web_push_stub.dart'
    if (dart.library.js_interop) '../core/business_web_push_web.dart' as browser_push;

/// Rings when the unread notification count goes up while the dashboard is
/// open, so a new order is heard even on devices without push turned on.
class BusinessOrderChime {
  BusinessOrderChime._();

  static int? _last;

  static void unread(int value) {
    final last = _last;
    _last = value;
    if (last != null && value > last) browser_push.playOrderChime();
  }

  /// Forget the count, e.g. after logging out.
  static void reset() => _last = null;
}
