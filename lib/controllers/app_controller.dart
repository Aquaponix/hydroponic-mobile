import 'package:flutter/foundation.dart';

import '../services/firebase_telemetry_service.dart';

import '../services/telemetry_service.dart';

class AppController extends ChangeNotifier {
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
  int? activeRelay;
  bool lastCommandSucceeded = true;
  TelemetryService service;
  final FirebaseTelemetryService? firebase;
  String? deniedEmail;
  bool signingIn = false,
      calibrationReady = false,
      _initialTargetsLoaded = false;
  bool get live => service is FirebaseTelemetryService;
  bool get online => !live || firebase!.online;
  bool get canCalibrate => !live || (online && calibrationReady);
  String get connectionLabel => live ? (online ? 'Online' : 'Offline') : 'Demo';
  AppController({TelemetryService? service})
    : service = service ?? MockTelemetryService(),
      firebase = service is FirebaseTelemetryService ? service : null {
    firebase?.addListener(_onTelemetry);
  }
  void _onTelemetry() {
    if (live) {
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
      ph7Voltage = (t.raw['cal_ph7_v'] as num?)?.toDouble() ?? 0;
      ph4Voltage = (t.raw['cal_ph4_v'] as num?)?.toDouble() ?? 0;
      tdsFactor = (t.raw['cal_tds_k'] as num?)?.toDouble() ?? 0;
      for (var i = 0; i < 4; i++) {
        volumes[i] = (t.raw['pump_ml10_${i + 1}'] as num?)?.toDouble() ?? 0;
      }
      if (firebase!.error != null) status = firebase!.error!;
      if (t.pump5 || !online) calibrationReady = false;
    }
    notifyListeners();
  }

  Future<void> login() async {
    if (signingIn || firebase == null) return;
    signingIn = true;
    deniedEmail = null;
    status = '';
    notifyListeners();
    try {
      _initialTargetsLoaded = false;
      service = firebase!;
      await firebase!.signIn();
      loggedIn = firebase!.authorized;
      if (!loggedIn) {
        final rejectedEmail = firebase!.email;
        deniedEmail = rejectedEmail;
        await firebase!.signOut();
      }
      if (loggedIn) {
        ph = service.current.spPh;
        tds = service.current.spTds;
      }
    } catch (e) {
      status = 'Login gagal: $e';
    } finally {
      signingIn = false;
      notifyListeners();
    }
  }

  void enterDemo() {
    service = MockTelemetryService();
    loggedIn = true;
    deniedEmail = null;
    pump = true;
    activeRelay = null;
    seconds = 0;
    ph = savedPh = 6;
    tds = savedTds = 1000;
    ph7Voltage = 2.508;
    ph4Voltage = 3.015;
    tdsFactor = 1.024;
    volumes.setAll(0, [20, 20, 20, 20]);
    refresh();
  }

  Future<void> logout() async {
    if (busy) return;
    await firebase?.signOut();
    service = firebase ?? MockTelemetryService();
    loggedIn = false;
    deniedEmail = null;
    calibrationReady = false;
    refresh();
  }

  @override
  void dispose() {
    firebase?.removeListener(_onTelemetry);
    firebase?.dispose();
    super.dispose();
  }

  bool dark = false,
      notifications = true,
      loggedIn = false,
      busy = false,
      pump = true;
  double ph = 6, tds = 1000, standard = 707, volume = 20;
  int selectedPump = 1, seconds = 0;
  String status = 'Belum ada kalibrasi pada sesi ini.';
  final List<String> logs = [];
  final List<double> volumes = [20, 20, 20, 20];
  void refresh() => notifyListeners();
  Future<bool> command(String cmd) async {
    if (busy) return false;
    busy = true;
    notifyListeners();
    try {
      await service.send(cmd);
      lastCommandSucceeded = true;
      if (live) {
        status = firebase!.lastCommandStatus;
        logs.insert(0, status);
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
      logs.insert(0, status);
    } catch (e) {
      lastCommandSucceeded = false;
      status = 'Gagal: $e';
    } finally {
      busy = false;
      notifyListeners();
    }
    return lastCommandSucceeded;
  }

  Future<void> targets() async {
    if (busy) return;
    final targetPh = ph;
    final targetTds = tds;
    if (!await command('SETPH:${targetPh.toStringAsFixed(2)}')) return;
    savedPh = targetPh;
    if (await command('SETTDS:${targetTds.round()}')) {
      savedTds = targetTds;
      status = live
          ? 'Target pH & TDS dikonfirmasi ESP32'
          : 'Target pH & TDS tersimpan pada simulasi';
      notifyListeners();
    }
  }

  Future<void> setPump(bool value) async {
    if (await command('SETPOMPA:${value ? 1 : 0}')) {
      if (live) calibrationReady = false;
      pump = value;
      notifyListeners();
    }
  }

  Future<void> test(int relay, {int duration = 2}) async {
    if (busy) return;
    if (live) {
      if (relay < 1 || relay > 5 || (duration == 10 && relay > 4)) return;
      await command('${duration == 10 ? 'TEST10' : 'TEST'}:$relay');
      return;
    }
    busy = true;
    seconds = duration;
    activeRelay = relay;
    notifyListeners();
    try {
      if (duration == 2) await service.send('TEST:$relay');
      while (seconds > 0) {
        await Future<void>.delayed(const Duration(seconds: 1));
        seconds--;
        notifyListeners();
      }
      status = 'Simulasi uji Relay $relay selesai';
      logs.insert(0, status);
    } catch (e) {
      status = 'Uji pompa gagal. Coba lagi.';
    } finally {
      busy = false;
      activeRelay = null;
      notifyListeners();
    }
  }

  Future<void> prepareCalibration() async {
    calibrationReady = await command('SETPOMPA:0');
    refresh();
  }

  Future<void> savePump() async {
    if (live) {
      if (volume < 1 || volume > 150 || !volume.isFinite) return;
      await command('CALPUMP:$selectedPump:${volume.toStringAsFixed(1)}');
      return;
    }
    volumes[selectedPump - 1] = volume;
    status =
        'Pompa ${pumpNames[selectedPump - 1]} tersimpan (${(20 / volume).toStringAsFixed(2)}×)';
    logs.insert(0, status);
    notifyListeners();
  }
}
