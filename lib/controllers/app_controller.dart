import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../services/fcm_service.dart';
import '../services/firebase_telemetry_service.dart';
import '../services/telemetry_service.dart';

class AppController extends ChangeNotifier {
  static const defaultStatus = 'Belum ada perintah pada sesi ini.';
  static const maxSessionLogs = 100;
  static const pumpNames = [
    'pH Up',
    'pH Down',
    'Nutrisi A',
    'Nutrisi B',
    'Sirkulasi',
  ];

  double savedPh = 6,
      savedTds = 1000,
      ph7Voltage = 2.508,
      ph4Voltage = 3.015,
      tdsFactor = 1.024;
  double? _livePh7Voltage, _livePh4Voltage, _liveTdsFactor;
  final List<double?> _liveVolumes = [null, null, null, null];
  final List<double?> _livePumpFactors = [null, null, null, null];

  int? activeRelay;
  bool lastCommandSucceeded = true;
  TelemetryService service;
  final FirebaseTelemetryService? firebase;
  final PushNotificationService? pushNotifications;
  String? deniedEmail;
  bool signingIn = false,
      calibrationReady = false,
      _initialTargetsLoaded = false,
      _disposed = false;

  bool get live => service is FirebaseTelemetryService;
  bool get online => !live || (firebase?.online ?? false);
  bool get canCalibrate => !live || (online && calibrationReady);
  bool get isTestingPump => activeRelay != null || seconds > 0;
  String get connectionLabel => live ? (online ? 'Online' : 'Offline') : 'Demo';
  int? get telemetryAgeSeconds => live ? firebase?.telemetryAgeSeconds : 0;
  String? get fcmToken => live ? pushNotifications?.token : null;
  bool get fcmPermissionDenied =>
      live && (pushNotifications?.permissionDenied ?? false);
  bool get fcmBusy => live && (pushNotifications?.busy ?? false);
  PushNotificationMessage? get pendingPushMessage =>
      live ? pushNotifications?.pendingTapMessage : null;
  PushNotificationMessage? consumePendingPushMessage() =>
      live ? pushNotifications?.consumePendingTapMessage() : null;
  double? get displayPh7Voltage => live ? _livePh7Voltage : ph7Voltage;
  double? get displayPh4Voltage => live ? _livePh4Voltage : ph4Voltage;
  double? get displayTdsFactor => live ? _liveTdsFactor : tdsFactor;

  double? pumpVolume(int index) =>
      live ? _liveVolumes[index] : volumes[index];

  double? pumpFlowRate(int index) {
    final v = pumpVolume(index);
    return v == null ? null : v / 10;
  }

  double? pumpFactor(int index) => live
      ? _livePumpFactors[index]
      : 20 / math.max(volumes[index], 1);

  void selectPump(int index) {
    if (index < 1 || index > 4) return;
    selectedPump = index;
    final saved = pumpVolume(index - 1);
    if (saved != null && saved >= 1 && saved <= 150 && saved.isFinite) {
      volume = saved;
    }
    _notify();
  }

  AppController({
    TelemetryService? service,
    this.pushNotifications,
    bool autoRestore = true,
  }) : service = service ?? MockTelemetryService(),
       firebase = service is FirebaseTelemetryService ? service : null {
    firebase?.addListener(_onTelemetry);
    pushNotifications?.addListener(_onPushUpdate);
    if (live && pushNotifications != null) {
      notifications = pushNotifications!.enabled;
    }
    if (autoRestore && firebase != null) {
      unawaited(restoreSession());
    }
  }

  void _onPushUpdate() {
    if (_disposed) return;
    if (live && pushNotifications != null) {
      notifications = pushNotifications!.enabled;
    }
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  static String formatError(Object error) {
    final text = error.toString();
    if (text.startsWith('Bad state: ')) return text.substring(11);
    if (text.startsWith('Invalid argument(s): ')) return text.substring(21);
    if (text.startsWith('Exception: ')) return text.substring(11);
    if (text.startsWith('TimeoutException after ')) {
      final colon = text.indexOf(': ');
      if (colon != -1) return text.substring(colon + 2);
    }
    return text;
  }

  void _addLog(String entry) {
    logs.insert(0, entry);
    if (logs.length > maxSessionLogs) {
      logs.removeRange(maxSessionLogs, logs.length);
    }
  }

  void _clearLiveCalibration() {
    _livePh7Voltage = null;
    _livePh4Voltage = null;
    _liveTdsFactor = null;
    calibratedPumps.clear();
    for (var i = 0; i < 4; i++) {
      _liveVolumes[i] = null;
      _livePumpFactors[i] = null;
    }
  }

  void _onTelemetry() {
    if (_disposed) return;
    if (live && firebase != null) {
      if (firebase!.accessRevoked) {
        loggedIn = false;
        calibrationReady = false;
        activeRelay = null;
        seconds = 0;
        deniedEmail = null;
        _initialTargetsLoaded = false;
        _clearLiveCalibration();
        unawaited(
          pushNotifications?.onUserSignedOut(firebase?.uid, revoked: true),
        );
        status =
            'Login gagal: ${firebase!.error ?? 'Izin akses akun dicabut.'}';
        _notify();
        return;
      }
      final t = service.current;
      pump = t.pump5;
      if (!_initialTargetsLoaded &&
          t.raw['sp_ph'] is num &&
          t.raw['sp_tds'] is num) {
        ph = t.spPh;
        tds = t.spTds;
        _initialTargetsLoaded = true;
      }
      final testing = RegExp(r'^TEST(?:10)? R([1-5])$').firstMatch(t.state);
      activeRelay = testing == null ? null : int.parse(testing.group(1)!);
      seconds = (t.raw['test_rem_s'] as num?)?.toInt() ?? 0;
      savedPh = t.spPh;
      savedTds = t.spTds;
      _livePh7Voltage = (t.raw['cal_ph7_v'] as num?)?.toDouble();
      _livePh4Voltage = (t.raw['cal_ph4_v'] as num?)?.toDouble();
      _liveTdsFactor = (t.raw['cal_tds_k'] as num?)?.toDouble();
      if (_livePh7Voltage != null) ph7Voltage = _livePh7Voltage!;
      if (_livePh4Voltage != null) ph4Voltage = _livePh4Voltage!;
      if (_liveTdsFactor != null) tdsFactor = _liveTdsFactor!;
      for (var i = 0; i < 4; i++) {
        final v = (t.raw['pump_ml10_${i + 1}'] as num?)?.toDouble();
        final k = (t.raw['pump_k_${i + 1}'] as num?)?.toDouble();
        _liveVolumes[i] = v;
        _livePumpFactors[i] = k;
        if (v != null) volumes[i] = v;
      }
      if (firebase!.error != null) {
        status = formatError(firebase!.error!);
      } else if (status.startsWith('Gagal membaca telemetry:')) {
        status = defaultStatus;
      }
      if (t.pump5 || !online) calibrationReady = false;
    }
    _notify();
  }

  Future<void> restoreSession() async {
    if (signingIn || loggedIn || firebase == null) return;
    if (!firebase!.hasSignedInUser) return;
    signingIn = true;
    deniedEmail = null;
    status = '';
    _notify();
    try {
      _initialTargetsLoaded = false;
      _clearLiveCalibration();
      service = firebase!;
      await firebase!.restore();
      if (_disposed) return;
      loggedIn = firebase!.authorized;
      if (!loggedIn) {
        final rejectedEmail = firebase!.email;
        if (rejectedEmail.isNotEmpty) deniedEmail = rejectedEmail;
        await firebase!.signOut();
      } else {
        status = defaultStatus;
        if (service.current.raw['sp_ph'] is num &&
            service.current.raw['sp_tds'] is num) {
          ph = service.current.spPh;
          tds = service.current.spTds;
          _initialTargetsLoaded = true;
        }
        final uid = firebase?.uid;
        if (pushNotifications != null && uid != null) {
          unawaited(pushNotifications!.onUserAuthorized(uid));
        }
      }
    } catch (e) {
      status = 'Login gagal: ${formatError(e)}';
    } finally {
      signingIn = false;
      _notify();
    }
  }

  Future<void> login() async {
    if (signingIn || firebase == null) return;
    signingIn = true;
    deniedEmail = null;
    status = '';
    _notify();
    try {
      _initialTargetsLoaded = false;
      _clearLiveCalibration();
      logs.clear();
      service = firebase!;
      await firebase!.signIn();
      if (_disposed) return;
      loggedIn = firebase!.authorized;
      if (!loggedIn) {
        final rejectedEmail = firebase!.email;
        deniedEmail = rejectedEmail;
        await firebase!.signOut();
      } else {
        status = defaultStatus;
        ph = service.current.spPh;
        tds = service.current.spTds;
        final uid = firebase?.uid;
        if (pushNotifications != null && uid != null) {
          unawaited(pushNotifications!.onUserAuthorized(uid));
        }
      }
    } catch (e) {
      status = 'Login gagal: ${formatError(e)}';
    } finally {
      signingIn = false;
      _notify();
    }
  }

  void enterDemo() {
    service = MockTelemetryService();
    loggedIn = true;
    deniedEmail = null;
    calibrationReady = false;
    _initialTargetsLoaded = false;
    lastCommandSucceeded = true;
    pump = true;
    activeRelay = null;
    seconds = 0;
    ph = savedPh = 6;
    tds = savedTds = 1000;
    ph7Voltage = 2.508;
    ph4Voltage = 3.015;
    tdsFactor = 1.024;
    volumes.setAll(0, [20, 20, 20, 20]);
    _clearLiveCalibration();
    logs.clear();
    status = defaultStatus;
    refresh();
  }

  Future<bool> setNotificationsEnabled(bool value) async {
    if (!live || pushNotifications == null) {
      notifications = value;
      _notify();
      return true;
    }
    final applied = await pushNotifications!.setEnabled(
      value,
      uid: firebase?.uid,
    );
    notifications = pushNotifications!.enabled;
    _notify();
    return applied;
  }

  Future<void> logout() async {
    if (busy) return;
    final wasLive = live;
    if (wasLive) {
      await pushNotifications?.onUserSignedOut(firebase?.uid);
      await firebase?.signOut();
    }
    if (_disposed) return;
    service = firebase ?? MockTelemetryService();
    loggedIn = false;
    deniedEmail = null;
    calibrationReady = false;
    _initialTargetsLoaded = false;
    activeRelay = null;
    seconds = 0;
    _clearLiveCalibration();
    logs.clear();
    status = defaultStatus;
    refresh();
  }

  @override
  void dispose() {
    _disposed = true;
    firebase?.removeListener(_onTelemetry);
    firebase?.dispose();
    pushNotifications?.removeListener(_onPushUpdate);
    pushNotifications?.dispose();
    super.dispose();
  }

  bool dark = false,
      notifications = true,
      loggedIn = false,
      busy = false,
      pump = true;
  double ph = 6, tds = 1000, standard = 707, volume = 20;
  int selectedPump = 1, seconds = 0;
  String status = defaultStatus;
  final List<String> logs = [];
  final List<double> volumes = [20, 20, 20, 20];
  final Set<int> calibratedPumps = {};
  void refresh() => _notify();

  Future<void> syncNow({bool reconnect = false}) async {
    if (_disposed) return;
    if (live && firebase != null) {
      await firebase!.syncNow(reconnect: reconnect);
    }
    _notify();
  }

  void setAppLifecycleState(bool resumed) {
    if (_disposed) return;
    if (live && firebase != null) {
      firebase!.setForeground(resumed);
    }
  }

  Future<bool> _sendUnlocked(String cmd) async {
    try {
      await service.send(cmd);
      lastCommandSucceeded = true;
      if (live) {
        status = firebase?.lastCommandStatus ?? 'Perintah $cmd berhasil';
        _addLog(status);
        return true;
      }
      if (cmd == 'CALPH7') ph7Voltage = 2.512;
      if (cmd == 'CALPH4') ph4Voltage = 3.015;
      if (cmd.startsWith('CALTDS:')) {
        tdsFactor = double.parse(cmd.split(':').last) / 705;
      }
      status = cmd == 'CALPH7'
          ? 'Kalibrasi pH 7 tersimpan'
          : cmd == 'CALPH4'
          ? 'Kalibrasi pH 4 tersimpan'
          : cmd.startsWith('CALTDS:')
          ? 'Kalibrasi TDS tersimpan'
          : 'Perintah $cmd berhasil';
      _addLog(status);
      return true;
    } catch (e) {
      lastCommandSucceeded = false;
      status = 'Gagal: ${formatError(e)}';
      return false;
    }
  }

  Future<bool> command(String cmd) async {
    if (busy) return false;
    busy = true;
    _notify();
    try {
      return await _sendUnlocked(cmd);
    } finally {
      busy = false;
      _notify();
    }
  }

  Future<void> targets() async {
    if (busy) return;
    busy = true;
    _notify();
    try {
      final targetPh = ph;
      final targetTds = tds;
      final phChanged = (targetPh - savedPh).abs() >= 0.005;
      final tdsChanged = targetTds.round() != savedTds.round();
      final sendPh = phChanged || !tdsChanged;
      final sendTds = tdsChanged || !phChanged;

      if (sendPh) {
        if (!await _sendUnlocked('SETPH:${targetPh.toStringAsFixed(2)}')) {
          return;
        }
        savedPh = targetPh;
      }
      if (sendTds) {
        if (!await _sendUnlocked('SETTDS:${targetTds.round()}')) {
          if (sendPh) {
            status =
                'Target pH tersimpan, tetapi TDS gagal dikirim: ${status.replaceFirst('Gagal: ', '')}';
          }
          return;
        }
        savedTds = targetTds;
      }
      status = live
          ? 'Target pH & TDS dikonfirmasi ESP32'
          : 'Target pH & TDS tersimpan pada simulasi';
    } finally {
      busy = false;
      _notify();
    }
  }

  Future<void> setPump(bool value) async {
    if (await command('SETPOMPA:${value ? 1 : 0}')) {
      if (live) calibrationReady = false;
      pump = value;
      _notify();
    }
  }

  Future<void> test(int relay, {int duration = 2}) async {
    if (busy || isTestingPump) return;
    if (live) {
      if (relay < 1 || relay > 5 || (duration == 10 && relay > 4)) return;
      await command('${duration == 10 ? 'TEST10' : 'TEST'}:$relay');
      return;
    }
    busy = true;
    seconds = duration;
    activeRelay = relay;
    _notify();
    try {
      if (duration == 2) await service.send('TEST:$relay');
      while (seconds > 0) {
        await Future<void>.delayed(const Duration(seconds: 1));
        if (_disposed || !loggedIn) return;
        seconds--;
        _notify();
      }
      status = 'Simulasi uji Relay $relay selesai';
      _addLog(status);
    } catch (e) {
      status = 'Uji pompa gagal. Coba lagi.';
    } finally {
      busy = false;
      activeRelay = null;
      _notify();
    }
  }

  Future<void> prepareCalibration() async {
    calibrationReady = await command('SETPOMPA:0');
    refresh();
  }

  Future<void> savePump() async {
    if (volume < 1 || volume > 150 || !volume.isFinite) {
      status = 'Volume terukur harus antara 1 sampai 150 mL.';
      _notify();
      return;
    }
    if (live) {
      if (await command('CALPUMP:$selectedPump:${volume.toStringAsFixed(1)}')) {
        calibratedPumps.add(selectedPump);
        _notify();
      }
      return;
    }
    volumes[selectedPump - 1] = volume;
    calibratedPumps.add(selectedPump);
    status =
        'Pompa ${pumpNames[selectedPump - 1]} tersimpan (${(20 / volume).toStringAsFixed(2)}× · ${(volume / 10).toStringAsFixed(2)} mL/detik)';
    _addLog(status);
    _notify();
  }
}
