import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'device_store.dart';

class NativeNotificationService {
  static const MethodChannel _channel = MethodChannel('com.alin.platform/native_notifications');

  final SupabaseClient client;
  final DeviceStore store;
  final String? Function() studentTokenProvider;
  final Future<void> Function()? onNotificationReceived;
  final Future<void> Function(Map<String, dynamic>)? onNotificationOpened;
  RealtimeChannel? _realtime;
  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _foregroundSub;
  StreamSubscription<RemoteMessage>? _openedSub;
  bool _started = false;
  final Set<String> _recentIds = <String>{};

  NativeNotificationService({
    required this.client,
    required this.store,
    required this.studentTokenProvider,
    this.onNotificationReceived,
    this.onNotificationOpened,
  });

  bool get _isAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  bool get _isIOS => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  bool get _supportsNativePush => _isAndroid || _isIOS;
  String get _pushPlatform => _isIOS ? 'ios' : 'android';

  Future<void> start() async {
    if (_started) return;
    _started = true;

    if (_supportsNativePush) {
      try {
        // Permission is intentionally NOT requested here. The store UI owns the
        // permission prompt so nothing appears over the splash screen.
        if (_isIOS) {
          await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
            alert: true,
            badge: true,
            sound: true,
          );
        }

        await _registerCurrentToken();
        _tokenRefreshSub = FirebaseMessaging.instance.onTokenRefresh.listen((token) {
          unawaited(_registerToken(token));
        });
        _foregroundSub = FirebaseMessaging.onMessage.listen((message) {
          unawaited(_handleFcmMessage(message));
        });
        _openedSub = FirebaseMessaging.onMessageOpenedApp.listen((message) {
          unawaited(_handleFcmOpened(message));
        });

        final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
        if (initialMessage != null) {
          unawaited(_handleFcmOpened(initialMessage));
        }
      } catch (_) {
        // Push setup is optional; realtime/store startup must continue.
      }
    }

    _realtime = client
        .channel('alin_flutter_public_notifications')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          callback: (payload) => unawaited(_handleRealtimeInsert(payload.newRecord)),
        )
        .subscribe();
  }

  Future<bool> notificationPermissionGranted() async {
    if (!_supportsNativePush) return true;

    if (_isAndroid) {
      try {
        final nativeGranted = await _channel.invokeMethod<bool>('permissionGranted');
        if (nativeGranted != null) return nativeGranted;
      } catch (_) {}
    }

    try {
      final settings = await FirebaseMessaging.instance.getNotificationSettings();
      return settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestNotificationPermission() async {
    if (!_supportsNativePush) return true;
    if (await notificationPermissionGranted()) {
      await _registerCurrentToken();
      return true;
    }

    if (_isAndroid) {
      try {
        final granted = await _channel.invokeMethod<bool>('requestPermission');
        if (granted == true) {
          await _registerCurrentToken();
          return true;
        }
      } catch (_) {}
    }

    try {
      final settings = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      final granted = settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
      if (granted) await _registerCurrentToken();
      return granted;
    } catch (_) {
      return false;
    }
  }

  /// Links this phone to the student who just signed in (or unlinks it after
  /// sign-out), so order updates reach the right person.
  Future<void> refreshRegistration() async {
    if (!_supportsNativePush || !_started) return;
    await _registerCurrentToken();
  }

  Future<bool> _waitForApnsToken() async {
    if (!_isIOS) return true;
    for (var attempt = 0; attempt < 12; attempt++) {
      try {
        final token = await FirebaseMessaging.instance.getAPNSToken();
        if (token != null && token.isNotEmpty) return true;
      } catch (_) {}
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    return false;
  }

  Future<void> _registerCurrentToken() async {
    try {
      if (!await _waitForApnsToken()) return;
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) await _registerToken(token);
    } catch (_) {}
  }

  Future<void> _registerToken(String token) async {
    try {
      final studentToken = studentTokenProvider();
      await client.rpc('alin_register_fcm_token', params: {
        'p_token': token,
        'p_device': store.deviceId(),
        'p_student_token': studentToken,
        'p_student_device': studentToken == null ? null : store.deviceId(),
        'p_platform': _pushPlatform,
      });
    } catch (_) {}
  }

  Future<void> _handleFcmMessage(RemoteMessage message) async {
    final id = '${message.data['notification_id'] ?? message.messageId ?? ''}'.trim();
    if (id.isNotEmpty) _remember(id);
    final title = (message.notification?.title ?? '${message.data['title'] ?? 'منصة آلين'}').trim();
    final body = (message.notification?.body ?? '${message.data['message'] ?? message.data['body'] ?? ''}').trim();

    // Android uses the existing native local notification channel while iOS
    // relies on Firebase Messaging foreground presentation options above.
    if (_isAndroid && body.isNotEmpty) {
      try {
        await _channel.invokeMethod<void>('showNotification', {
          'title': title.isEmpty ? 'منصة آلين' : title,
          'message': body,
        });
      } catch (_) {}
    }

    try {
      await onNotificationReceived?.call();
    } catch (_) {}
  }

  Future<void> _handleFcmOpened(RemoteMessage message) async {
    final payload = <String, dynamic>{
      ...message.data,
      if (message.messageId != null) 'message_id': message.messageId!,
      if (message.notification?.title != null) 'title': message.notification!.title!,
      if (message.notification?.body != null) 'message': message.notification!.body!,
    };
    try {
      await onNotificationOpened?.call(payload);
    } catch (_) {}
  }

  Future<void> _handleRealtimeInsert(Map<String, dynamic> row) async {
    final status = '${row['status'] ?? ''}'.trim().toLowerCase();
    final role = '${row['role'] ?? ''}'.trim().toLowerCase();
    final accountId = '${row['account_id'] ?? ''}'.trim();
    final id = '${row['id'] ?? ''}'.trim();
    final title = '${row['title'] ?? 'منصة آلين'}'.trim();
    final message = '${row['message'] ?? ''}'.trim();
    final expiresRaw = '${row['expires_at'] ?? ''}'.trim();
    if (status != 'active' || accountId.isNotEmpty || (role != 'all' && role != 'student')) return;
    if (message.isEmpty || (id.isNotEmpty && _recentIds.contains(id))) return;
    if (expiresRaw.isNotEmpty) {
      final expires = DateTime.tryParse(expiresRaw)?.toUtc();
      if (expires != null && expires.isBefore(DateTime.now().toUtc())) return;
    }
    if (id.isNotEmpty) _remember(id);
    if (_isAndroid) {
      try {
        await _channel.invokeMethod<void>('showNotification', {
          'title': title.isEmpty ? 'منصة آلين' : title,
          'message': message,
        });
      } catch (_) {}
    }
    try {
      await onNotificationReceived?.call();
    } catch (_) {}
  }

  void _remember(String id) {
    _recentIds.add(id);
    if (_recentIds.length > 80) _recentIds.remove(_recentIds.first);
  }

  Future<void> dispose() async {
    await _tokenRefreshSub?.cancel();
    await _foregroundSub?.cancel();
    await _openedSub?.cancel();
    _tokenRefreshSub = null;
    _foregroundSub = null;
    _openedSub = null;
    final realtime = _realtime;
    _realtime = null;
    _started = false;
    if (realtime != null) {
      try {
        await client.removeChannel(realtime);
      } catch (_) {}
    }
  }
}
