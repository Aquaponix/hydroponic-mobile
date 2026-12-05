import 'dart:async';
import 'dart:convert';
import 'dart:ui' show Color;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../firebase_options.dart';

const String fcmDefaultChannelId = 'hidroponik_alerts_channel';
const String fcmDefaultChannelName = 'Peringatan Hidroponik';
const String fcmDefaultChannelDescription =
    'Notifikasi sensor, dosing, dan status perangkat ESP32';
const String fcmAlertsTopic = 'hidroponik_alerts';
const String _fcmAndroidIcon = 'ic_stat_hidroponik';
const Color _fcmAndroidAccentColor = Color(0xFF16A34A);
const String _prefsNotificationsKey = 'fcm_notifications_enabled';

const AndroidNotificationChannel _alertsChannel = AndroidNotificationChannel(
  fcmDefaultChannelId,
  fcmDefaultChannelName,
  description: fcmDefaultChannelDescription,
  importance: Importance.high,
);

/// Deterministic RTDB-safe key for an FCM token (never contains `. # $ [ ] /`).
String fcmTokenKey(String token) {
  int hashA = 0x811c9dc5;
  int hashB = 0x9e3779b9;
  for (final codeUnit in token.codeUnits) {
    hashA ^= codeUnit;
    hashA = (hashA * 0x01000193) & 0xffffffff;
    hashB ^= (codeUnit + 31);
    hashB = (hashB * 0x01000193) & 0xffffffff;
  }
  final hexA = hashA.toRadixString(16).padLeft(8, '0');
  final hexB = hashB.toRadixString(16).padLeft(8, '0');
  return 't_$hexA$hexB';
}

/// Maps FCM `data['screen']` or `data['tab']` values to Home navigation tab index.
int? resolveNotificationTabIndex(Map<String, dynamic> data) {
  final raw = (data['screen'] ?? data['tab'])?.toString().trim().toLowerCase();
  if (raw == null || raw.isEmpty) return null;
  return switch (raw) {
    'dashboard' || 'beranda' || 'home' => 0,
    'control' || 'kontrol' => 1,
    'calibration' || 'kalibrasi' || 'sensor' || 'pump' || 'pompa' => 2,
    'history' || 'riwayat' || 'log' || 'logs' => 3,
    _ => null,
  };
}

class PushNotificationMessage {
  final String title;
  final String body;
  final Map<String, dynamic> data;
  final DateTime receivedAt;
  final bool openedFromTap;

  PushNotificationMessage({
    required this.title,
    required this.body,
    this.data = const {},
    DateTime? receivedAt,
    this.openedFromTap = false,
  }) : receivedAt = receivedAt ?? DateTime.now();

  int? get targetTabIndex => resolveNotificationTabIndex(data);

  String get displaySummary {
    if (title.isNotEmpty && body.isNotEmpty) return '$title: $body';
    if (title.isNotEmpty) return title;
    if (body.isNotEmpty) return body;
    return 'Notifikasi baru diterima.';
  }
}

PushNotificationMessage? parseRemoteMessage(
  RemoteMessage message, {
  required bool openedFromTap,
}) {
  final title =
      message.notification?.title?.trim() ??
      message.data['title']?.toString().trim() ??
      '';
  final body =
      message.notification?.body?.trim() ??
      message.data['body']?.toString().trim() ??
      message.data['message']?.toString().trim() ??
      '';
  if (title.isEmpty && body.isEmpty && message.data.isEmpty) return null;
  return PushNotificationMessage(
    title: title,
    body: body,
    data: Map<String, dynamic>.unmodifiable(message.data),
    receivedAt: message.sentTime ?? DateTime.now(),
    openedFromTap: openedFromTap,
  );
}

Future<void> _configureLocalNotifications(
  FlutterLocalNotificationsPlugin plugin, {
  DidReceiveNotificationResponseCallback? onTap,
}) async {
  const initSettings = InitializationSettings(
    android: AndroidInitializationSettings(_fcmAndroidIcon),
  );
  await plugin.initialize(
    settings: initSettings,
    onDidReceiveNotificationResponse: onTap,
  );
  await plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >()
      ?.createNotificationChannel(_alertsChannel);
}

Future<void> _showLocalNotification(
  FlutterLocalNotificationsPlugin plugin,
  PushNotificationMessage message, {
  required int id,
}) async {
  final payload = jsonEncode({
    'title': message.title,
    'body': message.body,
    'data': message.data,
  });
  await plugin.show(
    id: id,
    title: message.title.isEmpty ? 'Hidroponik Pintar' : message.title,
    body: message.body.isEmpty ? null : message.body,
    notificationDetails: const NotificationDetails(
      android: AndroidNotificationDetails(
        fcmDefaultChannelId,
        fcmDefaultChannelName,
        channelDescription: fcmDefaultChannelDescription,
        icon: _fcmAndroidIcon,
        color: _fcmAndroidAccentColor,
        importance: Importance.high,
        priority: Priority.high,
      ),
    ),
    payload: payload,
  );
}

/// Handles FCM messages received while the app is in the background or terminated.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
    // Android displays `notification` payloads automatically in background/terminated
    // state; only render locally for data-only pushes to avoid duplicate alerts.
    if (message.notification != null) return;
    final parsed = parseRemoteMessage(message, openedFromTap: false);
    if (parsed == null || (parsed.title.isEmpty && parsed.body.isEmpty)) return;
    final plugin = FlutterLocalNotificationsPlugin();
    await _configureLocalNotifications(plugin);
    await _showLocalNotification(plugin, parsed, id: message.hashCode);
  } catch (_) {
    // Background isolate must fail safely without crashing the app process.
  }
}

abstract class PushNotificationService extends ChangeNotifier {
  bool get enabled;
  bool get permissionDenied;
  bool get busy;
  String? get token;
  String? get lastError;
  PushNotificationMessage? get pendingTapMessage;

  PushNotificationMessage? consumePendingTapMessage();

  Future<void> initialize();

  Future<void> onUserAuthorized(String uid);

  /// Enables or disables push notifications.
  /// Returns `true` when the requested state was applied, or `false` if OS
  /// permission blocked enabling notifications.
  Future<bool> setEnabled(bool value, {String? uid});

  Future<void> onUserSignedOut(String? uid, {bool revoked = false});
}

class FcmService extends PushNotificationService {
  final FirebaseMessaging messaging;
  final FirebaseDatabase database;
  final FlutterLocalNotificationsPlugin _localNotifications;

  FcmService({
    required this.messaging,
    required this.database,
    FlutterLocalNotificationsPlugin? localNotifications,
  }) : _localNotifications =
           localNotifications ?? FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _enabled = true;
  bool _permissionDenied = false;
  bool _busy = false;
  bool _disposed = false;
  String? _token;
  String? _activeUid;
  String? _lastError;
  PushNotificationMessage? _pendingTapMessage;

  final List<StreamSubscription<dynamic>> _subscriptions = [];

  @override
  bool get enabled => _enabled;

  @override
  bool get permissionDenied => _permissionDenied;

  @override
  bool get busy => _busy;

  @override
  String? get token => _token;

  @override
  String? get lastError => _lastError;

  @override
  PushNotificationMessage? get pendingTapMessage => _pendingTapMessage;

  @override
  PushNotificationMessage? consumePendingTapMessage() {
    final msg = _pendingTapMessage;
    _pendingTapMessage = null;
    return msg;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  Future<void> initialize() async {
    if (_initialized || _disposed) return;
    _initialized = true;

    try {
      final prefs = await SharedPreferences.getInstance();
      _enabled = prefs.getBool(_prefsNotificationsKey) ?? true;
    } catch (_) {
      _enabled = true;
    }

    try {
      if (!kIsWeb) {
        await _configureLocalNotifications(
          _localNotifications,
          onTap: _handleLocalNotificationTap,
        );
      }
      await messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
      final settings = await messaging.getNotificationSettings();
      _permissionDenied =
          settings.authorizationStatus == AuthorizationStatus.denied;
    } catch (e) {
      _lastError = e.toString();
    }

    _subscriptions.add(
      FirebaseMessaging.onMessage.listen((message) {
        unawaited(_handleForegroundMessage(message));
      }),
    );

    _subscriptions.add(
      FirebaseMessaging.onMessageOpenedApp.listen((message) {
        final parsed = parseRemoteMessage(message, openedFromTap: true);
        if (parsed != null) {
          _pendingTapMessage = parsed;
          _notify();
        }
      }),
    );

    _subscriptions.add(
      // ignore: deprecated_member_use
      messaging.onTokenRefresh.listen((newToken) {
        unawaited(_handleTokenRefresh(newToken));
      }),
    );

    try {
      final initial = await messaging.getInitialMessage();
      if (initial != null) {
        final parsed = parseRemoteMessage(initial, openedFromTap: true);
        if (parsed != null) {
          _pendingTapMessage = parsed;
        }
      }
    } catch (_) {
      // Ignore initial message lookup failures on unsupported platforms.
    }

    _notify();
  }

  void _handleLocalNotificationTap(NotificationResponse response) {
    final raw = response.payload;
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      final data = decoded['data'];
      _pendingTapMessage = PushNotificationMessage(
        title: decoded['title']?.toString() ?? '',
        body: decoded['body']?.toString() ?? '',
        data: data is Map ? Map<String, dynamic>.from(data) : const {},
        openedFromTap: true,
      );
      _notify();
    } catch (_) {
      // Ignore malformed local payload.
    }
  }

  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    if (!_enabled || _disposed) return;
    final parsed = parseRemoteMessage(message, openedFromTap: false);
    if (parsed == null || (parsed.title.isEmpty && parsed.body.isEmpty)) return;
    try {
      await _showLocalNotification(
        _localNotifications,
        parsed,
        id: message.messageId?.hashCode ?? DateTime.now().millisecondsSinceEpoch ~/ 1000,
      );
    } catch (_) {
      // Ignore notification rendering error in foreground.
    }
  }

  Future<void> _handleTokenRefresh(String newToken) async {
    if (_disposed || newToken.isEmpty) return;
    final previous = _token;
    _token = newToken;
    if (_activeUid != null && _enabled) {
      if (previous != null && previous != newToken) {
        await _removeTokenFromDatabase(_activeUid!, previous);
      }
      await _saveTokenToDatabase(_activeUid!, newToken);
    }
    _notify();
  }

  Future<bool> _requestOsPermission() async {
    final settings = await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    final granted =
        settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
    _permissionDenied = !granted;
    return granted;
  }

  Future<void> _persistEnabled(bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsNotificationsKey, value);
    } catch (_) {
      // Non-fatal if local preferences are unavailable.
    }
  }

  Future<void> _saveTokenToDatabase(String uid, String token) async {
    if (token.isEmpty || token.length > 512) return;
    final platform = defaultTargetPlatform == TargetPlatform.iOS
        ? 'ios'
        : 'android';
    try {
      await database.ref('fcm_tokens/$uid/${fcmTokenKey(token)}').set({
        'token': token,
        'platform': platform,
        'updated_at': ServerValue.timestamp,
      });
    } catch (_) {
      // Best-effort sync; rules may not be deployed yet and must not block FCM.
    }
  }

  Future<void> _removeTokenFromDatabase(String uid, String token) async {
    if (token.isEmpty) return;
    try {
      await database.ref('fcm_tokens/$uid/${fcmTokenKey(token)}').remove();
    } catch (_) {
      // Best-effort cleanup.
    }
  }

  @override
  Future<void> onUserAuthorized(String uid) async {
    if (_disposed) return;
    await initialize();
    _activeUid = uid;
    _lastError = null;
    if (!_enabled) {
      try {
        await messaging.unsubscribeFromTopic(fcmAlertsTopic);
      } catch (_) {}
      _notify();
      return;
    }
    _busy = true;
    _notify();
    try {
      final granted = await _requestOsPermission();
      if (!granted) {
        _enabled = false;
        await _persistEnabled(false);
        try {
          await messaging.unsubscribeFromTopic(fcmAlertsTopic);
        } catch (_) {}
        return;
      }
      await messaging.subscribeToTopic(fcmAlertsTopic);
      // ignore: deprecated_member_use
      final fetched = await messaging.getToken();
      if (fetched != null && fetched.isNotEmpty) {
        _token = fetched;
        await _saveTokenToDatabase(uid, fetched);
      }
    } catch (e) {
      _lastError = e.toString();
    } finally {
      _busy = false;
      _notify();
    }
  }

  @override
  Future<bool> setEnabled(bool value, {String? uid}) async {
    if (_disposed || _busy) return false;
    await initialize();
    if (uid != null && uid.isNotEmpty) _activeUid = uid;
    _busy = true;
    _lastError = null;
    _notify();
    try {
      if (value) {
        final granted = await _requestOsPermission();
        if (!granted) {
          _enabled = false;
          await _persistEnabled(false);
          return false;
        }
        _enabled = true;
        await _persistEnabled(true);
        await messaging.subscribeToTopic(fcmAlertsTopic);
        // ignore: deprecated_member_use
        final fetched = await messaging.getToken();
        if (fetched != null && fetched.isNotEmpty) {
          _token = fetched;
          if (_activeUid != null) {
            await _saveTokenToDatabase(_activeUid!, fetched);
          }
        }
        return true;
      } else {
        _enabled = false;
        await _persistEnabled(false);
        try {
          await messaging.unsubscribeFromTopic(fcmAlertsTopic);
        } catch (_) {}
        if (_activeUid != null && _token != null) {
          await _removeTokenFromDatabase(_activeUid!, _token!);
        }
        return true;
      }
    } catch (e) {
      _lastError = e.toString();
      return false;
    } finally {
      _busy = false;
      _notify();
    }
  }

  @override
  Future<void> onUserSignedOut(String? uid, {bool revoked = false}) async {
    if (_disposed) return;
    final targetUid = uid ?? _activeUid;
    try {
      await messaging.unsubscribeFromTopic(fcmAlertsTopic);
    } catch (_) {}
    if (!revoked && targetUid != null && _token != null) {
      await _removeTokenFromDatabase(targetUid, _token!);
    }
    _activeUid = null;
    _pendingTapMessage = null;
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
    super.dispose();
  }
}
