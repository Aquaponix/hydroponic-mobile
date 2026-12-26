import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iot_hidroponik_app/controllers/app_controller.dart';
import 'package:iot_hidroponik_app/models/telemetry.dart';
import 'package:iot_hidroponik_app/screens/home.dart';
import 'package:iot_hidroponik_app/screens/profile_screen.dart';
import 'package:iot_hidroponik_app/services/fcm_service.dart';
import 'package:iot_hidroponik_app/services/firebase_telemetry_service.dart';
import 'package:iot_hidroponik_app/theme/app_theme.dart';

class _FakePushService extends PushNotificationService {
  bool _enabled = true;
  bool _permissionDenied = false;
  final bool _busy = false;
  String? _token = 'fcm-token-test-123456';
  String? _lastError;
  PushNotificationMessage? _pendingTap;

  bool allowPermission = true;
  final List<String> events = [];

  @override
  bool get enabled => _enabled;

  @override
  bool get permissionDenied => _permissionDenied;

  @override
  bool get busy => _busy;

  @override
  String? get token => _enabled ? _token : null;

  @override
  String? get lastError => _lastError;

  @override
  PushNotificationMessage? get pendingTapMessage => _pendingTap;

  @override
  PushNotificationMessage? consumePendingTapMessage() {
    final msg = _pendingTap;
    _pendingTap = null;
    return msg;
  }

  void simulateTap(PushNotificationMessage msg) {
    _pendingTap = msg;
    notifyListeners();
  }

  @override
  Future<void> initialize() async {
    events.add('init');
  }

  @override
  Future<void> onUserAuthorized(String uid) async {
    events.add('authorized:$uid');
    if (!allowPermission) {
      _permissionDenied = true;
      _enabled = false;
    } else {
      _permissionDenied = false;
      _token = 'fcm-token-$uid';
    }
    notifyListeners();
  }

  @override
  Future<bool> setEnabled(bool value, {String? uid}) async {
    events.add('setEnabled:$value:${uid ?? ''}');
    if (value && !allowPermission) {
      _permissionDenied = true;
      _enabled = false;
      notifyListeners();
      return false;
    }
    _permissionDenied = false;
    _enabled = value;
    notifyListeners();
    return true;
  }

  @override
  Future<void> onUserSignedOut(String? uid, {bool revoked = false}) async {
    events.add('signOut:${uid ?? ''}:revoked=$revoked');
    _pendingTap = null;
    notifyListeners();
  }
}

class _FakeFirebaseForFcm extends ChangeNotifier
    implements FirebaseTelemetryService {
  @override
  Telemetry current = Telemetry.fromJson({'cloud_ready': true});
  @override
  bool authorized = false;
  @override
  bool connected = false;
  @override
  bool accessRevoked = false;
  @override
  String? error;
  @override
  String lastCommandStatus = 'Berhasil';
  @override
  int offsetMs = 0;

  bool signedIn = false;
  final List<String> callOrder = [];

  @override
  bool get hasSignedInUser => signedIn;

  @override
  String? get uid => signedIn ? 'uid-fcm-01' : null;

  @override
  String get email => 'operator@hidroponik.test';

  @override
  String get userName => 'Operator FCM';

  @override
  String get projectId => 'hidroponik-iot-2026';

  @override
  int get serverNowMs => DateTime.now().millisecondsSinceEpoch + offsetMs;

  @override
  int? get telemetryAgeSeconds => current.ageSeconds(serverNowMs);

  @override
  bool get online => authorized && connected;

  @override
  void setForeground(bool foreground) {}

  @override
  Future<void> syncNow({bool reconnect = false}) async {}

  void revoke() {
    accessRevoked = true;
    authorized = false;
    error = 'Akses dicabut';
    notifyListeners();
  }

  @override
  Future<void> signIn() async {
    signedIn = true;
    await restore();
  }

  @override
  Future<void> restore() async {
    authorized = signedIn;
    connected = signedIn;
    notifyListeners();
  }

  @override
  Future<void> send(String command) async {}

  @override
  Future<List<Map<String, dynamic>>> history(
    Duration range, {
    int maxRows = FirebaseTelemetryService.maxHistoryRows,
  }) async => const [];

  @override
  Future<void> signOut({bool preserveRevoked = false}) async {
    callOrder.add('firebase.signOut');
    signedIn = false;
    authorized = false;
    connected = false;
    notifyListeners();
  }

  @override
  FirebaseAuth get auth => throw UnimplementedError();

  @override
  FirebaseDatabase get database => throw UnimplementedError();
}

void main() {
  test('fcmTokenKey generates deterministic RTDB-safe keys', () {
    const token = 'd1a2:APA91bF.example#token\$with[illegal]/chars';
    final key1 = fcmTokenKey(token);
    final key2 = fcmTokenKey(token);
    final otherKey = fcmTokenKey('${token}2');

    expect(key1, equals(key2));
    expect(key1, isNot(equals(otherKey)));
    expect(RegExp(r'^t_[0-9a-f]{16}$').hasMatch(key1), isTrue);
    expect(key1.contains(RegExp(r'[.#$\[\]/]')), isFalse);
  });

  test('resolveNotificationTabIndex maps screen and tab payloads accurately', () {
    expect(resolveNotificationTabIndex({'screen': 'dashboard'}), 0);
    expect(resolveNotificationTabIndex({'screen': 'Beranda'}), 0);
    expect(resolveNotificationTabIndex({'screen': 'control'}), 1);
    expect(resolveNotificationTabIndex({'tab': 'kontrol'}), 1);
    expect(resolveNotificationTabIndex({'screen': 'calibration'}), 2);
    expect(resolveNotificationTabIndex({'screen': 'pompa'}), 2);
    expect(resolveNotificationTabIndex({'screen': 'history'}), 3);
    expect(resolveNotificationTabIndex({'tab': 'riwayat'}), 3);
    expect(resolveNotificationTabIndex({'screen': 'unknown'}), isNull);
    expect(resolveNotificationTabIndex({}), isNull);
  });

  test('parseRemoteMessage extracts notification and data-only payloads', () {
    const notifMessage = RemoteMessage(
      notification: RemoteNotification(
        title: 'Sensor pH Error',
        body: 'Periksa probe pH di tandon.',
      ),
      data: {'screen': 'history'},
    );
    final parsedNotif = parseRemoteMessage(notifMessage, openedFromTap: true);
    expect(parsedNotif, isNotNull);
    expect(parsedNotif!.title, 'Sensor pH Error');
    expect(parsedNotif.body, 'Periksa probe pH di tandon.');
    expect(parsedNotif.targetTabIndex, 3);
    expect(parsedNotif.openedFromTap, isTrue);

    const dataOnlyMessage = RemoteMessage(
      data: {
        'title': 'Dosing Selesai',
        'message': 'Nutrisi AB selesai dicampur.',
        'screen': 'control',
      },
    );
    final parsedData = parseRemoteMessage(dataOnlyMessage, openedFromTap: false);
    expect(parsedData, isNotNull);
    expect(parsedData!.title, 'Dosing Selesai');
    expect(parsedData.body, 'Nutrisi AB selesai dicampur.');
    expect(parsedData.targetTabIndex, 1);

    const emptyMessage = RemoteMessage();
    expect(parseRemoteMessage(emptyMessage, openedFromTap: false), isNull);
  });

  test('AppController wires FCM lifecycle across login, toggle, revocation, and logout', () async {
    final fb = _FakeFirebaseForFcm();
    final push = _FakePushService();
    final c = AppController(
      service: fb,
      pushNotifications: push,
      autoRestore: false,
    );
    addTearDown(c.dispose);

    await c.login();
    await Future<void>.delayed(Duration.zero);
    expect(c.loggedIn, isTrue);
    expect(push.events, contains('authorized:uid-fcm-01'));
    expect(c.fcmToken, 'fcm-token-uid-fcm-01');

    // Turning notifications off updates service and state.
    expect(await c.setNotificationsEnabled(false), isTrue);
    expect(c.notifications, isFalse);
    expect(c.fcmToken, isNull);

    // Permission denial prevents enabling notifications.
    push.allowPermission = false;
    expect(await c.setNotificationsEnabled(true), isFalse);
    expect(c.notifications, isFalse);
    expect(c.fcmPermissionDenied, isTrue);

    // Re-enabling after permission granted works cleanly.
    push.allowPermission = true;
    expect(await c.setNotificationsEnabled(true), isTrue);
    expect(c.notifications, isTrue);

    // Logout must clean up FCM while UID is still authenticated, before Firebase signOut.
    push.events.clear();
    await c.logout();
    expect(c.loggedIn, isFalse);
    expect(push.events, contains('signOut:uid-fcm-01:revoked=false'));
    expect(fb.callOrder, contains('firebase.signOut'));

    // Mid-session access revocation unsubscribes FCM as revoked.
    await c.login();
    await Future<void>.delayed(Duration.zero);
    push.events.clear();
    fb.revoke();
    expect(c.loggedIn, isFalse);
    expect(push.events, contains('signOut:uid-fcm-01:revoked=true'));
  });

  testWidgets('Home routes to target tab when push notification is tapped', (
    tester,
  ) async {
    final fb = _FakeFirebaseForFcm()
      ..signedIn = true
      ..authorized = true
      ..connected = true;
    final push = _FakePushService();
    final c = AppController(
      service: fb,
      pushNotifications: push,
      autoRestore: false,
    )..loggedIn = true;
    addTearDown(c.dispose);

    await tester.pumpWidget(
      ListenableBuilder(
        listenable: c,
        builder: (context, _) => MaterialApp(
          theme: AppTheme.build(false),
          home: Home(c),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Dashboard'), findsOneWidget);

    push.simulateTap(
      PushNotificationMessage(
        title: 'Peringatan pH',
        body: 'pH di luar rentang ideal.',
        data: const {'screen': 'history'},
        openedFromTap: true,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Riwayat & Log'), findsOneWidget);
    expect(
      find.text('Peringatan pH: pH di luar rentang ideal.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Live ProfileScreen shows Push FCM status, toggle feedback, and copy token', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1400);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    String? copiedText;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copiedText = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });

    final fb = _FakeFirebaseForFcm()
      ..signedIn = true
      ..authorized = true
      ..connected = true;
    final push = _FakePushService();
    final c = AppController(
      service: fb,
      pushNotifications: push,
      autoRestore: false,
    )..loggedIn = true;
    addTearDown(c.dispose);

    await tester.pumpWidget(
      ListenableBuilder(
        listenable: c,
        builder: (context, _) => MaterialApp(
          theme: AppTheme.build(false),
          home: ProfileScreen(c: c, onBack: () {}, onLogout: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Push FCM aktif'), findsOneWidget);
    expect(find.text('Push FCM'), findsOneWidget);
    expect(find.text('Aktif'), findsOneWidget);
    expect(find.text('Token FCM'), findsOneWidget);

    // Copy token copies exact token string and shows SnackBar.
    await tester.tap(find.text('Salin'));
    await tester.pumpAndSettle();
    expect(copiedText, 'fcm-token-test-123456');
    expect(find.text('Token FCM disalin'), findsOneWidget);

    // Toggle notifications off updates subtitle and badge.
    await tester.tap(find.byType(Switch).last);
    await tester.pumpAndSettle();
    expect(c.notifications, isFalse);
    expect(find.text('Push FCM nonaktif'), findsOneWidget);
    expect(find.text('Nonaktif'), findsOneWidget);
    expect(find.text('Token FCM'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
