import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../models/telemetry.dart';
import 'telemetry_service.dart';
import 'command_mailbox.dart';

class FirebaseTelemetryService extends ChangeNotifier
    implements TelemetryService {
  static const int maxHistoryRows = 5000;
  static const Duration clockInterval = Duration(seconds: 1);
  static const Duration fallbackSyncInterval = Duration(seconds: 12);
  static const Duration syncTimeout = Duration(seconds: 8);
  final FirebaseAuth auth;
  final FirebaseDatabase database;
  FirebaseTelemetryService({required this.auth, required this.database});
  @override
  Telemetry current = Telemetry.fromJson({});
  bool authorized = false, connected = false, accessRevoked = false;
  String? error;
  String lastCommandStatus = '';
  int offsetMs = 0;
  StreamSubscription<DatabaseEvent>? _allowedSub;
  StreamSubscription<DatabaseEvent>? _connectedSub;
  StreamSubscription<DatabaseEvent>? _offsetSub;
  StreamSubscription<DatabaseEvent>? _telemetrySub;
  Timer? _clock;
  Timer? _resubscribeTimer;
  Completer<void>? _pending;
  CommandAcknowledgement? _ack;
  bool _googleInitialized = false;
  bool _disposed = false;
  bool _telemetryHealthy = true;
  bool _appInForeground = true;
  bool _syncing = false;
  bool _lastReportedOnline = false;
  int _clockTicks = 0;
  int _resubscribeAttempts = 0;
  DateTime? _lastServerActivityAt;

  bool get hasSignedInUser => auth.currentUser != null;
  String? get uid => auth.currentUser?.uid;
  String get email => auth.currentUser?.email ?? '';
  String get userName => auth.currentUser?.displayName ?? email;
  String get projectId => database.app.options.projectId;
  int get serverNowMs => DateTime.now().millisecondsSinceEpoch + offsetMs;
  int? get telemetryAgeSeconds => current.ageSeconds(serverNowMs);
  bool get online =>
      authorized &&
      connected &&
      current.raw['cloud_ready'] == true &&
      current.isFresh(serverNowMs);

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _applyTelemetryValue(Object? value) {
    try {
      current = Telemetry.fromJson(
        value is Map ? Map<String, dynamic>.from(value) : {},
      );
      error = null;
      _telemetryHealthy = true;
      _resubscribeAttempts = 0;
      _resubscribeTimer?.cancel();
      _resubscribeTimer = null;
      _lastServerActivityAt = DateTime.now();
      final result = _ack?.result(current);
      if (result != null && _pending?.isCompleted == false) {
        lastCommandStatus = result;
        _pending!.complete();
      }
    } catch (e) {
      error = e.toString();
      if (_pending?.isCompleted == false) _pending!.completeError(e);
    }
    _lastReportedOnline = online;
    _notify();
  }

  void _scheduleTelemetryResubscribe() {
    if (_disposed || !authorized || _resubscribeTimer != null) return;
    final delaySec = (_resubscribeAttempts + 1) * 3;
    final cappedSec = delaySec > 15 ? 15 : delaySec;
    if (_resubscribeAttempts < 5) _resubscribeAttempts++;
    _resubscribeTimer = Timer(Duration(seconds: cappedSec), () {
      _resubscribeTimer = null;
      if (!_disposed && authorized) {
        unawaited(syncNow(reconnect: true));
      }
    });
  }

  Future<void> _attachTelemetryListener() async {
    await _telemetrySub?.cancel();
    _telemetrySub = null;
    if (_disposed || !authorized) return;
    final ref = database.ref('hidroponik/telemetry');
    try {
      unawaited(ref.keepSynced(true));
    } catch (_) {
      // Ignore if offline persistence/keepSynced is unavailable.
    }
    _telemetrySub = ref.onValue.listen(
      (event) => _applyTelemetryValue(event.snapshot.value),
      onError: (Object e) {
        final message = e.toString().toLowerCase();
        if (message.contains('permission')) {
          _handleAccessRevoked();
          return;
        }
        error = 'Gagal membaca telemetry: $e';
        _telemetryHealthy = false;
        if (_pending?.isCompleted == false) _pending!.completeError(e);
        _scheduleTelemetryResubscribe();
        _notify();
      },
      onDone: () {
        if (_disposed || !authorized) return;
        _telemetryHealthy = false;
        _scheduleTelemetryResubscribe();
        _notify();
      },
    );
  }

  void _onClockTick(Timer _) {
    if (_disposed || !authorized) return;
    _clockTicks++;
    final nowOnline = online;
    final onlineChanged = nowOnline != _lastReportedOnline;
    if (onlineChanged) {
      _lastReportedOnline = nowOnline;
      _notify();
    } else if (_clockTicks % 5 == 0) {
      _notify();
    }
    if (_appInForeground && (!nowOnline || !_telemetryHealthy)) {
      final last = _lastServerActivityAt;
      if (last == null ||
          DateTime.now().difference(last) >= fallbackSyncInterval) {
        unawaited(syncNow(reconnect: !connected || !_telemetryHealthy));
      }
    }
  }

  void setForeground(bool foreground) {
    if (_disposed) return;
    final resuming = foreground && !_appInForeground;
    _appInForeground = foreground;
    if (resuming && authorized) {
      unawaited(syncNow(reconnect: true));
    }
  }

  Future<void> syncNow({bool reconnect = false}) async {
    if (_disposed || !authorized || _syncing) return;
    _syncing = true;
    _lastServerActivityAt = DateTime.now();
    try {
      if (reconnect) {
        try {
          await auth.currentUser?.getIdToken();
        } catch (_) {
          // Ignore transient token refresh failure; RTDB retry will handle it.
        }
        if (!connected || !_telemetryHealthy) {
          try {
            await database.goOffline();
          } catch (_) {}
        }
        try {
          await database.goOnline();
        } catch (_) {}
        if (!_telemetryHealthy && authorized && !_disposed) {
          await _attachTelemetryListener();
        }
      }
      final snap = await database
          .ref('hidroponik/telemetry')
          .get()
          .timeout(syncTimeout);
      if (_disposed || !authorized) return;
      _applyTelemetryValue(snap.value);
    } on TimeoutException {
      if (_disposed || !authorized) return;
      _telemetryHealthy = false;
      try {
        await database.goOffline();
        await database.goOnline();
      } catch (_) {}
      if (authorized && !_disposed) {
        await _attachTelemetryListener();
      }
      _lastReportedOnline = online;
      _notify();
    } catch (e) {
      if (_disposed || !authorized) return;
      final message = e.toString().toLowerCase();
      if (message.contains('permission')) {
        _handleAccessRevoked();
        return;
      }
      _lastReportedOnline = online;
      _notify();
    } finally {
      _syncing = false;
    }
  }

  Future<void> signIn() async {
    accessRevoked = false;
    if (!_googleInitialized) {
      await GoogleSignIn.instance.initialize();
      _googleInitialized = true;
    }
    final GoogleSignInAccount account;
    try {
      account = await GoogleSignIn.instance.authenticate();
    } on GoogleSignInException catch (e) {
      final detail = e.description?.trim();
      if (e.code == GoogleSignInExceptionCode.canceled) {
        final suffix = (detail != null && detail.isNotEmpty)
            ? ' ($detail)'
            : '';
        throw StateError(
          'Login dibatalkan atau ditolak perangkat. Silakan pilih akun Google, atau pastikan SHA/keystore aplikasi cocok$suffix.',
        );
      }
      final suffix = (detail != null && detail.isNotEmpty) ? ': $detail' : '';
      throw StateError(
        'Login Google belum berhasil (${e.code.name}$suffix). Periksa koneksi dan konfigurasi akun.',
      );
    }
    final token = account.authentication.idToken;
    if (token == null) {
      throw StateError('Google tidak mengembalikan token login.');
    }
    await auth.signInWithCredential(
      GoogleAuthProvider.credential(idToken: token),
    );
    try {
      await restore();
    } catch (_) {
      await _stop();
      rethrow;
    }
  }

  Future<void> restore() async {
    await _stop();
    if (_disposed) return;
    accessRevoked = false;
    final user = auth.currentUser;
    if (user == null) return;
    if (!user.emailVerified) {
      _notify();
      return;
    }
    try {
      await database.goOnline();
    } catch (_) {}
    final allowed = await database.ref('allowed_users/${user.uid}').get();
    if (_disposed) return;
    authorized = allowed.value == true;
    if (!authorized) {
      _notify();
      return;
    }
    _allowedSub = database
        .ref('allowed_users/${user.uid}')
        .onValue
        .listen(
          (event) {
            if (event.snapshot.value != true && authorized) {
              _handleAccessRevoked();
            }
          },
          onError: (Object e) {
            final message = e.toString().toLowerCase();
            if (message.contains('permission')) {
              _handleAccessRevoked();
            }
          },
        );
    _connectedSub = database.ref('.info/connected').onValue.listen((event) {
      final wasConnected = connected;
      connected = event.snapshot.value == true;
      _lastReportedOnline = online;
      _notify();
      if (connected && !wasConnected && authorized && !_disposed) {
        unawaited(syncNow(reconnect: !_telemetryHealthy));
      }
    });
    _offsetSub = database.ref('.info/serverTimeOffset').onValue.listen((
      event,
    ) {
      final nextOffset = (event.snapshot.value as num?)?.toInt() ?? 0;
      if (nextOffset != offsetMs) {
        offsetMs = nextOffset;
        _lastReportedOnline = online;
        _notify();
      }
    });
    _telemetryHealthy = true;
    await _attachTelemetryListener();
    if (_disposed || !authorized) return;
    _clockTicks = 0;
    _lastReportedOnline = online;
    _clock = Timer.periodic(clockInterval, _onClockTick);
    _notify();
  }

  void _handleAccessRevoked() {
    if (accessRevoked || _disposed) return;
    accessRevoked = true;
    error = 'Izin akses akun dicabut. Hubungi pengelola sistem.';
    unawaited(signOut(preserveRevoked: true));
  }

  @override
  Future<void> send(String command) async {
    if (!online) {
      throw StateError(
        'ESP32 offline atau telemetry lebih dari ${Telemetry.freshWindowMs ~/ 1000} detik.',
      );
    }
    if (_pending != null) throw StateError('Tunggu hasil perintah sebelumnya.');
    if (command.length > 63 || !RegExp(r'^[A-Z0-9:+.]+$').hasMatch(command)) {
      throw ArgumentError('Format perintah tidak valid.');
    }
    final raw = current.raw;
    if (raw['schema_version'] != 1 ||
        raw['boot_id'] == null ||
        raw['cmd_seq'] is! num) {
      throw StateError('Versi telemetry ESP32 tidak didukung.');
    }
    _ack = CommandAcknowledgement(
      raw['boot_id']!,
      (raw['cmd_seq'] as num).toInt(),
      command,
    );
    final pending = _pending = Completer<void>();
    // Attach the error handler before the transaction so early device failures are observed.
    final outcome = pending.future
        .then<Object?>(
          (_) => null,
          onError: (Object error, StackTrace stack) => error,
        )
        .timeout(
          const Duration(seconds: 25),
          onTimeout: () => TimeoutException(
            'Belum ada konfirmasi ESP32. Periksa alat; jangan ulangi uji pompa otomatis.',
          ),
        );

    Object? writeError;
    try {
      final token = await auth.currentUser?.getIdToken();
      if (token == null) throw StateError('Login diperlukan.');
      if (!online) throw StateError('Koneksi ESP32 terputus.');
      await claimCommand(
        Uri.parse(database.app.options.databaseURL!),
        token,
        command,
      );
    } catch (e) {
      writeError = e;
      if (!pending.isCompleted) pending.completeError(e);
    }
    try {
      final failure = await outcome;
      if (writeError != null) throw writeError;
      if (failure != null) throw failure;
    } finally {
      _pending = null;
      _ack = null;
    }
  }

  Future<List<Map<String, dynamic>>> history(
    Duration range, {
    int maxRows = maxHistoryRows,
  }) async {
    if (!authorized) throw StateError('Akses belum diberikan.');
    final end = DateTime.now().millisecondsSinceEpoch + offsetMs;
    final start = end - range.inMilliseconds;
    final rows = <Map<String, dynamic>>[];
    final seen = <String>{};
    num cursor = start;
    String? key;
    while (rows.length < maxRows) {
      Query query = database.ref('hidroponik/history').orderByChild('ts');
      query = key == null
          ? query.startAt(cursor)
          : query.startAfter(cursor, key: key);
      final page = await query.endAt(end).limitToFirst(500).get();
      if (_disposed) return rows;
      final children = page.children.toList();
      num? lastTs;
      String? lastKey;
      for (final child in children) {
        if (child.value is! Map) continue;
        final row = Map<String, dynamic>.from(child.value as Map);
        final ts = row['ts'];
        if (ts is! num) continue;
        lastTs = ts;
        lastKey = child.key;
        final id = row['event_id'] as String? ?? child.key ?? '$ts';
        if (seen.add(id)) {
          rows.add(row);
          if (rows.length >= maxRows) break;
        }
      }
      if (children.length < 500 || lastTs == null || lastKey == null) break;
      cursor = lastTs;
      key = lastKey;
    }
    rows.sort(
      (a, b) => ((a['ts'] as num?) ?? 0).compareTo((b['ts'] as num?) ?? 0),
    );
    return rows;
  }

  Future<void> signOut({bool preserveRevoked = false}) async {
    await _stop();
    if (!preserveRevoked) accessRevoked = false;
    await auth.signOut();
    try {
      if (!_googleInitialized) {
        await GoogleSignIn.instance.initialize();
        _googleInitialized = true;
      }
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Ignore Google sign-out errors if Play Services is unavailable.
    }
    _notify();
  }

  Future<void> _stop() async {
    _clock?.cancel();
    _clock = null;
    _resubscribeTimer?.cancel();
    _resubscribeTimer = null;
    await _allowedSub?.cancel();
    _allowedSub = null;
    await _connectedSub?.cancel();
    _connectedSub = null;
    await _offsetSub?.cancel();
    _offsetSub = null;
    await _telemetrySub?.cancel();
    _telemetrySub = null;
    authorized = connected = false;
    _telemetryHealthy = true;
    _syncing = false;
    _lastReportedOnline = false;
    _clockTicks = 0;
    _resubscribeAttempts = 0;
    _lastServerActivityAt = null;
    current = Telemetry.fromJson({});
    if (_pending?.isCompleted == false) {
      _pending!.completeError(StateError('Sesi berakhir.'));
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_stop());
    super.dispose();
  }
}
