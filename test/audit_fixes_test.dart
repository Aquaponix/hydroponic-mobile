import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iot_hidroponik_app/controllers/app_controller.dart';
import 'package:iot_hidroponik_app/models/telemetry.dart';
import 'package:iot_hidroponik_app/screens/control_screen.dart';
import 'package:iot_hidroponik_app/screens/dashboard_screen.dart';
import 'package:iot_hidroponik_app/screens/firebase_history_screen.dart';
import 'package:iot_hidroponik_app/screens/home.dart';
import 'package:iot_hidroponik_app/screens/login_screen.dart';
import 'package:iot_hidroponik_app/screens/profile_screen.dart';
import 'package:iot_hidroponik_app/screens/pump_calibration_screen.dart';
import 'package:iot_hidroponik_app/screens/sensor_calibration_screen.dart';
import 'package:iot_hidroponik_app/services/firebase_telemetry_service.dart';
import 'package:iot_hidroponik_app/services/telemetry_service.dart';
import 'package:iot_hidroponik_app/theme/app_theme.dart';
import 'package:iot_hidroponik_app/widgets/hydro_widgets.dart';
import 'package:iot_hidroponik_app/widgets/trend_chart.dart';
import 'package:package_info_plus/package_info_plus.dart';

class _ConfigurableTelemetryService implements TelemetryService {
  Telemetry snapshot;
  final List<String> commands = [];
  final Map<String, Object> errorsByCommand = {};
  final List<Completer<void>> pending = [];
  bool manualComplete = false;

  _ConfigurableTelemetryService({this.snapshot = const Telemetry()});

  @override
  Telemetry get current => snapshot;

  @override
  Future<void> send(String command) async {
    commands.add(command);
    if (manualComplete) {
      final completer = Completer<void>();
      pending.add(completer);
      return completer.future;
    }
    final err = errorsByCommand[command];
    if (err != null) throw err;
  }
}

class _LiveMockController extends AppController {
  bool isOnline;
  _LiveMockController({
    required TelemetryService super.service,
    this.isOnline = true,
  });

  @override
  bool get live => true;

  @override
  bool get online => isOnline;
}

class _FakeFirebaseService extends ChangeNotifier
    implements FirebaseTelemetryService {
  @override
  Telemetry current = Telemetry.fromJson({});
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

  bool signedInUser = false;
  bool shouldAuthorizeOnRestore = true;
  Object? signInError;
  int signOutCalls = 0;
  int historyCalls = 0;
  int syncCalls = 0;
  int reconnectSyncCalls = 0;
  bool foreground = true;
  int? fakeAgeSeconds;
  final List<String> sentCommands = [];
  List<Map<String, dynamic>> historyRows = [];

  @override
  bool get hasSignedInUser => signedInUser;
  @override
  String? get uid => signedInUser ? 'operator-uid-1' : null;
  @override
  String get email => 'operator@example.com';
  @override
  String get userName => 'Operator Hidroponik';
  @override
  String get projectId => 'hidroponik-test-project';
  @override
  int get serverNowMs => DateTime.now().millisecondsSinceEpoch + offsetMs;
  @override
  int? get telemetryAgeSeconds => fakeAgeSeconds ?? current.ageSeconds(serverNowMs);
  @override
  bool get online =>
      authorized && connected && current.raw['cloud_ready'] == true;

  @override
  void setForeground(bool value) {
    final resuming = value && !foreground;
    foreground = value;
    if (resuming && authorized) {
      unawaited(syncNow(reconnect: true));
    }
  }

  @override
  Future<void> syncNow({bool reconnect = false}) async {
    syncCalls++;
    if (reconnect) reconnectSyncCalls++;
    notifyListeners();
  }

  void pushTelemetry(Map<String, dynamic> raw) {
    current = Telemetry.fromJson(raw);
    notifyListeners();
  }

  void triggerRevocation() {
    accessRevoked = true;
    authorized = false;
    error = 'Izin akses akun dicabut. Hubungi pengelola sistem.';
    notifyListeners();
  }

  @override
  Future<void> signIn() async {
    if (signInError != null) throw signInError!;
    signedInUser = true;
    await restore();
  }

  @override
  Future<void> restore() async {
    accessRevoked = false;
    authorized = signedInUser && shouldAuthorizeOnRestore;
    connected = authorized;
    notifyListeners();
  }

  @override
  Future<void> send(String command) async {
    sentCommands.add(command);
    lastCommandStatus = 'OK: $command';
  }

  @override
  Future<List<Map<String, dynamic>>> history(
    Duration range, {
    int maxRows = FirebaseTelemetryService.maxHistoryRows,
  }) async {
    historyCalls++;
    return historyRows;
  }

  @override
  Future<void> signOut({bool preserveRevoked = false}) async {
    signOutCalls++;
    signedInUser = false;
    authorized = false;
    connected = false;
    if (!preserveRevoked) accessRevoked = false;
    notifyListeners();
  }

  @override
  FirebaseAuth get auth => throw UnimplementedError();

  @override
  FirebaseDatabase get database => throw UnimplementedError();
}

void main() {
  testWidgets(
    'Hubungi Admin button opens info dialog instead of triggering Google login',
    (tester) async {
      var loginCalls = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(false),
          home: LoginScreen(
            onDemo: () {},
            onLogin: () => loginCalls++,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Butuh izin akses? Hubungi Admin ↗'));
      await tester.pumpAndSettle();

      expect(loginCalls, 0);
      expect(find.text('Izin Akses'), findsOneWidget);
      await tester.tap(find.text('Mengerti'));
      await tester.pumpAndSettle();
      expect(find.text('Izin Akses'), findsNothing);
    },
  );

  testWidgets(
    'ProfileScreen intercepts system back via PopScope and shows live version',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 1400);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      PackageInfo.setMockInitialValues(
        appName: 'Hidroponik Pintar',
        packageName: 'com.aquaponix.hidroponik',
        version: '3.2.1',
        buildNumber: '42',
        buildSignature: '',
      );
      var backPressed = 0;
      final c = AppController()..enterDemo();
      addTearDown(c.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(false),
          home: ProfileScreen(
            c: c,
            onBack: () => backPressed++,
            onLogout: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Versi Aplikasi v3.2.1 • Hidroponik Pintar IoT'),
        findsOneWidget,
      );

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(backPressed, 1);
    },
  );

  test(
    'AppController.targets holds busy lock atomically and skips unchanged field',
    () async {
      final service = _ConfigurableTelemetryService()..manualComplete = true;
      final c = AppController(service: service);
      addTearDown(c.dispose);

      // Only pH changed: should send only SETPH.
      c.ph = 6.30;
      final onlyPh = c.targets();
      expect(c.busy, isTrue);
      expect(service.commands, ['SETPH:6.30']);
      service.pending.removeAt(0).complete();
      await onlyPh;
      expect(c.busy, isFalse);
      expect(c.savedPh, 6.30);

      // Both changed: busy must remain true between SETPH and SETTDS.
      service.commands.clear();
      c.ph = 5.90;
      c.tds = 1150;
      var busyDroppedBetweenCommands = false;
      c.addListener(() {
        if (service.commands.length == 1 && !c.busy) {
          busyDroppedBetweenCommands = true;
        }
      });
      final both = c.targets();
      expect(service.commands, ['SETPH:5.90']);
      service.pending.removeAt(0).complete();
      await Future<void>.delayed(Duration.zero);
      expect(c.busy, isTrue);
      expect(busyDroppedBetweenCommands, isFalse);
      expect(service.commands, ['SETPH:5.90', 'SETTDS:1150']);
      service.pending.removeAt(0).complete();
      await both;
      expect(c.busy, isFalse);
      expect(c.savedPh, 5.90);
      expect(c.savedTds, 1150);
    },
  );

  test(
    'AppController reports partial target failure when SETTDS fails after SETPH',
    () async {
      final service = _ConfigurableTelemetryService();
      service.errorsByCommand['SETTDS:1250'] = TimeoutException(
        'Belum ada konfirmasi ESP32.',
        const Duration(seconds: 25),
      );
      final c = AppController(service: service);
      addTearDown(c.dispose);

      c.ph = 6.20;
      c.tds = 1250;
      await c.targets();

      expect(c.savedPh, 6.20);
      expect(c.savedTds, 1000);
      expect(c.status, contains('Target pH tersimpan, tetapi TDS gagal'));
      expect(c.status, isNot(contains('TimeoutException after')));
    },
  );

  test(
    'AppController cleans error prefixes, session state, and guards demo savePump',
    () async {
      final service = _ConfigurableTelemetryService();
      service.errorsByCommand['CALPH7'] = StateError('Ditolak: sibuk');
      final c = AppController(service: service);
      addTearDown(c.dispose);

      expect(await c.command('CALPH7'), isFalse);
      expect(c.status, 'Gagal: Ditolak: sibuk');
      expect(c.status, isNot(contains('Bad state:')));

      c.volume = 0;
      await c.savePump();
      expect(c.volumes[0], 20);
      expect(c.status, contains('1 sampai 150'));

      c.logs.add('stale-log');
      c.enterDemo();
      expect(c.logs, isEmpty);
      expect(c.status, AppController.defaultStatus);

      c.logs.add('demo-log');
      await c.logout();
      expect(c.loggedIn, isFalse);
      expect(c.logs, isEmpty);
      expect(c.status, AppController.defaultStatus);
    },
  );

  test(
    'Live AppController auto-restores session, syncs pump_k, and kicks revoked user',
    () async {
      final fb = _FakeFirebaseService()..signedInUser = true;
      final c = AppController(service: fb);
      addTearDown(c.dispose);

      // Let constructor's restoreSession complete.
      await Future<void>.delayed(Duration.zero);
      expect(c.loggedIn, isTrue);
      expect(c.live, isTrue);

      // Missing calibration fields stay null (never 0).
      expect(c.displayPh7Voltage, isNull);
      expect(c.pumpFactor(0), isNull);

      // Push live telemetry with firmware pump_k and active TEST10 countdown.
      fb.pushTelemetry({
        'cloud_ready': true,
        'ph_ok': true,
        'ph': 6.05,
        'tds_ok': true,
        'tds': 980,
        'dht_ok': true,
        'temp': 25.5,
        'hum': 66.0,
        'sp_ph': 6.1,
        'sp_tds': 1050,
        'pump5': false,
        'state': 'TEST10 R2',
        'test_rem_s': 6,
        'cal_ph7_v': 2.501,
        'cal_ph4_v': 3.012,
        'cal_tds_k': 1.05,
        'pump_ml10_2': 18.5,
        'pump_k_2': 1.08,
      });

      expect(c.ph, 6.1);
      expect(c.tds, 1050);
      expect(c.activeRelay, 2);
      expect(c.seconds, 6);
      expect(c.isTestingPump, isTrue);
      expect(c.displayPh7Voltage, 2.501);
      expect(c.pumpVolume(1), 18.5);
      expect(c.pumpFactor(1), 1.08);

      // Clear test state so live commands can execute.
      fb.pushTelemetry({
        'cloud_ready': true,
        'pump5': false,
        'state': 'CAL HOLD',
        'test_rem_s': 0,
      });
      expect(c.isTestingPump, isFalse);

      await c.prepareCalibration();
      expect(c.calibrationReady, isTrue);
      expect(fb.sentCommands, contains('SETPOMPA:0'));

      c.selectedPump = 2;
      c.volume = 18;
      await c.savePump();
      expect(fb.sentCommands, contains('CALPUMP:2:18.0'));

      await c.test(2, duration: 10);
      expect(fb.sentCommands, contains('TEST10:2'));

      // Mid-session UID revocation must log user out with message.
      fb.triggerRevocation();
      expect(c.loggedIn, isFalse);
      expect(c.calibrationReady, isFalse);
      expect(c.status, startsWith('Login gagal:'));
    },
  );

  test(
    'Live login handles unauthorized UID denial and signIn errors cleanly',
    () async {
      final fb = _FakeFirebaseService()..shouldAuthorizeOnRestore = false;
      final c = AppController(service: fb, autoRestore: false);
      addTearDown(c.dispose);

      await c.login();
      expect(c.loggedIn, isFalse);
      expect(c.deniedEmail, 'operator@example.com');
      expect(fb.signOutCalls, 1);

      fb.signInError = StateError('Login dibatalkan.');
      await c.login();
      expect(c.deniedEmail, isNull);
      expect(c.status, 'Login gagal: Login dibatalkan.');
    },
  );

  testWidgets(
    'Home lazy-loads FirebaseHistoryScreen only when Riwayat tab is visited',
    (tester) async {
      final fb = _FakeFirebaseService()
        ..signedInUser = true
        ..authorized = true
        ..connected = true;
      final c = AppController(service: fb, autoRestore: false)..loggedIn = true;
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

      // History must NOT be queried while user stays on Dashboard.
      expect(fb.historyCalls, 0);

      // Tapping Riwayat tab triggers history fetch lazily.
      await tester.tap(find.text('Riwayat').last);
      await tester.pumpAndSettle();
      expect(fb.historyCalls, 1);
      expect(
        find.text('Belum ada riwayat ESP32 pada rentang ini.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Calibration screens validate Form before submitting invalid input',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 1900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      final service = _ConfigurableTelemetryService();
      final c = AppController(service: service)..loggedIn = true;
      addTearDown(c.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(false),
          home: Scaffold(body: SensorCalibrationScreen(c: c)),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('input-Nilai Larutan Standar (ppm)')),
        '9999',
      );
      await tester.pump();
      await tester.tap(find.text('Simpan Kalibrasi TDS'));
      await tester.pumpAndSettle();
      expect(service.commands, isEmpty);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(false),
          home: Scaffold(body: PumpCalibrationScreen(c: c)),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('input-Volume Terukur (mL)')),
        '0',
      );
      await tester.pump();
      await tester.tap(find.text('Simpan Kalibrasi Pompa'));
      await tester.pumpAndSettle();
      expect(c.volumes[0], 20);
    },
  );

  testWidgets(
    'Live pump countdown stays locked while ESP32 test_rem_s is active',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 1400);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      final service = _ConfigurableTelemetryService();
      final c = _LiveMockController(service: service, isOnline: true)
        ..calibrationReady = true
        ..activeRelay = 2
        ..seconds = 7;
      addTearDown(c.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(false),
          home: Scaffold(body: PumpCalibrationScreen(c: c)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('00:07'), findsOneWidget);
      expect(find.text('Menguji'), findsOneWidget);
      final runBtn = tester.widget<PrimaryAction>(
        find.widgetWithText(PrimaryAction, 'Jalankan Uji 10 Detik'),
      );
      expect(runBtn.onPressed, isNull);
    },
  );

  testWidgets(
    'Dashboard reflects offline state, sensor fault, and operation mode accurately',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 1400);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      final service = _ConfigurableTelemetryService(
        snapshot: Telemetry.fromJson({
          'ph_ok': false,
          'tds_ok': true,
          'tds': 950,
          'dht_ok': true,
          'temp': 26.5,
          'hum': 70,
          'state': 'SNS ERR',
          'pump5': true,
        }),
      );
      final c = _LiveMockController(service: service, isOnline: true);
      addTearDown(c.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(false),
          home: Scaffold(body: DashboardScreen(c: c)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Periksa sensor: data tidak valid'), findsOneWidget);
      expect(find.text('Proteksi'), findsOneWidget);
      // Only TDS is OK (ph_ok == false), so only 1 OK badge appears.
      expect(find.text('OK'), findsOneWidget);

      c.isOnline = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(false),
          home: Scaffold(body: DashboardScreen(c: c)),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'ESP32 offline atau data telemetry lebih dari ${Telemetry.freshWindowMs ~/ 1000} detik.',
        ),
        findsOneWidget,
      );
      expect(find.text('Offline'), findsOneWidget);
      expect(find.text('Tidak terhubung'), findsOneWidget);
      expect(find.text('OK'), findsNothing);
      expect(find.textContaining('26.5'), findsNothing);
      expect(find.textContaining('70.0'), findsNothing);
      expect(find.textContaining('950'), findsNothing);
      expect(find.text('SNS ERR'), findsNothing);
    },
  );

  testWidgets(
    'FirebaseHistoryScreen renders charts, lazy events, error state, and safe CSV',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 1800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      final now = DateTime(2026, 12, 5, 12, 0).millisecondsSinceEpoch;
      final sampleRows = <Map<String, dynamic>>[
        {
          'ts': now - 3600000,
          'type': 'telemetry',
          'ph_ok': true,
          'ph': 6.1,
          'tds_ok': true,
          'tds': 980,
          'dht_ok': true,
          'temp': 26.0,
          'hum': 68.0,
          'message': 'sample 1',
          'event_id': 'e1',
        },
        {
          'ts': now,
          'type': 'telemetry',
          'ph_ok': false,
          'ph': 99.0,
          'tds_ok': true,
          'tds': 1020,
          'dht_ok': true,
          'temp': 27.2,
          'hum': 71.0,
          'message': '=CMD()',
          'event_id': 'e2',
        },
        {
          'ts': now + 1000,
          'type': 'dosing',
          'message': 'Dosing Nutrisi A 1.5 detik',
          'event_id': 'e3',
        },
      ];

      final requestedRanges = <Duration>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(false),
          home: Scaffold(
            body: FirebaseHistoryScreen(
              currentTelemetry: const Telemetry(spPh: 6.0, spTds: 1000),
              loader: (range) async {
                requestedRanges.add(range);
                return sampleRows;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(requestedRanges, [const Duration(days: 1)]);
      expect(find.text('3 catatan • waktu lokal'), findsOneWidget);
      expect(find.text('pH Air'), findsOneWidget);
      expect(find.text('TDS (ppm)'), findsOneWidget);
      expect(find.text('Dosing Nutrisi A 1.5 detik'), findsOneWidget);

      // Ensure semantics never say 'target null ppm'.
      final charts = tester.widgetList<TrendChart>(find.byType(TrendChart));
      expect(charts.length, 4);
      for (final chart in charts) {
        expect(chart.semanticsLabel, isNotNull);
        expect(chart.semanticsLabel, isNot(contains('null')));
      }

      // Switching range reloads history with 7 days.
      await tester.tap(find.text('7 Hari'));
      await tester.pumpAndSettle();
      expect(requestedRanges.last, const Duration(days: 7));

      // CSV formatting checks: readable time, invalid ph omitted, formula escaped.
      final csv = FirebaseHistoryScreen.buildCsv(sampleRows);
      expect(
        csv,
        contains('ts,time_local,type,message,event_id,ph,tds,temp,hum'),
      );
      expect(csv, contains('"\'=CMD()"'));
      expect(csv, isNot(contains('"99.0"')));

      // Error state renders cleanly.
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(false),
          home: Scaffold(
            body: FirebaseHistoryScreen(
              loader: (_) => Future.error(StateError('Jaringan putus')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Riwayat gagal dimuat:'), findsOneWidget);
    },
  );

  testWidgets(
    'NumberControl clamps out-of-range slider and TrendChart guards edge cases',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(false),
          home: Scaffold(
            body: Column(
              children: [
                NumberControl(
                  label: 'OutOfRange',
                  value: 99,
                  min: 4.5,
                  max: 7.5,
                  step: 0.05,
                  slider: true,
                  onChanged: (_) {},
                ),
                const TrendChart(
                  values: [6.0, null, 6.2],
                  secondary: [20.0, 95.0, 60.0],
                  min: 6.0,
                  max: 6.0,
                  color: Colors.green,
                  times: ['00:00', '12:00'],
                  ph: true,
                  target: 6.0,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Pump calibration tracks flow rate (mL/detik), syncs per-pump volume, and tracks 4-pump progress',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 1800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      final c = AppController()..enterDemo();
      addTearDown(c.dispose);

      await tester.pumpWidget(
        ListenableBuilder(
          listenable: c,
          builder: (context, _) => MaterialApp(
            theme: AppTheme.build(false),
            home: Scaffold(body: PumpCalibrationScreen(c: c)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('0/4 Selesai'), findsOneWidget);
      expect(find.textContaining('dtk'), findsNothing);

      // Select Nutrisi A (R3), enter 18 mL -> 1.80 mL/detik, save.
      await tester.tap(find.text('Pompa Nutrisi A (R3)').first);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('input-Volume Terukur (mL)')),
        '18',
      );
      await tester.pumpAndSettle();
      expect(find.text('1.80 mL/detik'), findsOneWidget);

      await tester.tap(find.text('Simpan Kalibrasi Pompa'));
      await tester.pumpAndSettle();
      expect(c.volumes[2], 18);
      expect(c.pumpFlowRate(2), closeTo(1.8, 0.001));
      expect(c.calibratedPumps, {3});
      expect(find.text('1/4 Selesai'), findsOneWidget);

      // Switching to Nutrisi B (R4) syncs volume back to R4's saved 20 mL.
      await tester.tap(find.text('Pompa Nutrisi B (R4)').first);
      await tester.pumpAndSettle();
      expect(c.volume, 20);
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('input-Volume Terukur (mL)')),
            )
            .controller!
            .text,
        '20',
      );

      // Tapping R3 in the summary list restores its saved 18 mL.
      final summaryR3 = find.text('Pompa Nutrisi A (R3)').last;
      await tester.ensureVisible(summaryR3);
      await tester.pumpAndSettle();
      await tester.tap(summaryR3);
      await tester.pumpAndSettle();
      expect(c.selectedPump, 3);
      expect(c.volume, 18);
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('input-Volume Terukur (mL)')),
            )
            .controller!
            .text,
        '18',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Dashboard shows non-blocking DHT22 warning and ControlScreen warns above 1000 ppm',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 1400);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      final service = _ConfigurableTelemetryService(
        snapshot: Telemetry.fromJson({
          'ph_ok': true,
          'ph': 6.0,
          'tds_ok': true,
          'tds': 900,
          'dht_ok': false,
          'state': 'OPTIMAL',
          'pump5': true,
        }),
      );
      final c = _LiveMockController(service: service, isOnline: true);
      addTearDown(c.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(false),
          home: Scaffold(body: DashboardScreen(c: c)),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Sensor udara (DHT22) bermasalah · dosing pH/TDS tetap berjalan',
        ),
        findsOneWidget,
      );
      expect(find.text('Otomatis'), findsOneWidget);

      c.tds = 1200;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(false),
          home: Scaffold(body: ControlScreen(c: c)),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Sensor SEN0244 optimal di 0–1000 ppm'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Lifecycle resume and Dashboard pull-to-refresh trigger live reconnect sync',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 1400);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      final fb = _FakeFirebaseService()
        ..signedInUser = true
        ..authorized = true
        ..connected = true
        ..fakeAgeSeconds = 8;
      fb.pushTelemetry({
        'cloud_ready': true,
        'ph_ok': true,
        'ph': 6.0,
        'tds_ok': true,
        'tds': 950,
        'dht_ok': true,
        'temp': 26.5,
        'hum': 68.0,
        'state': 'OPTIMAL',
        'pump5': true,
      });
      final c = AppController(service: fb, autoRestore: false)..loggedIn = true;
      addTearDown(c.dispose);

      // Going background then resuming triggers a reconnect sync.
      c.setAppLifecycleState(false);
      expect(fb.reconnectSyncCalls, 0);
      c.setAppLifecycleState(true);
      expect(fb.reconnectSyncCalls, 1);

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

      expect(
        find.text('Diperbarui 8 detik lalu · Tarik ke bawah untuk muat ulang'),
        findsOneWidget,
      );

      // Tapping Online badge forces manual reconnect sync.
      await tester.tap(find.text('Online'));
      await tester.pumpAndSettle();
      expect(fb.reconnectSyncCalls, 2);

      // Pull-to-refresh on Dashboard also triggers reconnect sync.
      await tester.fling(
        find.byKey(const PageStorageKey('dashboard')),
        const Offset(0, 350),
        1000,
      );
      await tester.pumpAndSettle();
      expect(fb.reconnectSyncCalls, greaterThanOrEqualTo(3));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ControlScreen exposes Emergency OFF during DFT rest and immediate wake via Switch',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 1400);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      final service = _ConfigurableTelemetryService(
        snapshot: Telemetry.fromJson({
          'ph_ok': true,
          'ph': 6.0,
          'tds_ok': true,
          'tds': 950,
          'state': 'OPTIMAL',
          'pump5': false,
        }),
      );
      final c = _LiveMockController(service: service, isOnline: true)
        ..pump = false;
      addTearDown(c.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(false),
          home: Scaffold(body: ControlScreen(c: c)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Relay 5 Jeda Otomatis (Siklus DFT)'), findsOneWidget);
      expect(find.text('Emergency ON'), findsOneWidget);
      expect(find.text('Emergency OFF'), findsOneWidget);

      await tester.tap(find.text('Emergency OFF'));
      await tester.pumpAndSettle();
      expect(service.commands, ['SETPOMPA:0']);

      await tester.tap(find.text('Emergency ON'));
      await tester.pumpAndSettle();
      expect(service.commands, ['SETPOMPA:0', 'SETPOMPA:1']);
    },
  );
}
