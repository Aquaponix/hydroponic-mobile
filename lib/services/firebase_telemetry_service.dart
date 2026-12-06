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
  final FirebaseAuth auth;
  final FirebaseDatabase database;
  FirebaseTelemetryService({required this.auth, required this.database});
  @override
  Telemetry current = Telemetry.fromJson({});
  bool authorized = false, connected = false, accessRevoked = false;
  String? error;
  String lastCommandStatus = '';
  int offsetMs = 0;
  final List<StreamSubscription<DatabaseEvent>> _subscriptions = [];
  Timer? _clock;
  Completer<void>? _pending;
  CommandAcknowledgement? _ack;
  bool _googleInitialized = false;
  bool _disposed = false;

  bool get hasSignedInUser => auth.currentUser != null;
  String? get uid => auth.currentUser?.uid;
  String get email => auth.currentUser?.email ?? '';
  String get userName => auth.currentUser?.displayName ?? email;
  String get projectId => database.app.options.projectId;
  bool get online =>
      authorized &&
      connected &&
      current.raw['cloud_ready'] == true &&
      current.isFresh(DateTime.now().millisecondsSinceEpoch + offsetMs);

  void _notify() {
    if (!_disposed) notifyListeners();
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
    final allowed = await database.ref('allowed_users/${user.uid}').get();
    if (_disposed) return;
    authorized = allowed.value == true;
    if (!authorized) {
      _notify();
      return;
    }
    _subscriptions.add(
      database.ref('allowed_users/${user.uid}').onValue.listen((event) {
        if (event.snapshot.value != true && authorized) {
          _handleAccessRevoked();
        }
      }),
    );
    _subscriptions.add(
      database.ref('.info/connected').onValue.listen((event) {
        connected = event.snapshot.value == true;
        _notify();
      }),
    );
    _subscriptions.add(
      database.ref('.info/serverTimeOffset').onValue.listen((event) {
        final nextOffset = (event.snapshot.value as num?)?.toInt() ?? 0;
        if (nextOffset != offsetMs) {
          offsetMs = nextOffset;
          _notify();
        }
      }),
    );
    _subscriptions.add(
      database
          .ref('hidroponik/telemetry')
          .onValue
          .listen(
            (event) {
              try {
                final value = event.snapshot.value;
                current = Telemetry.fromJson(
                  value is Map ? Map<String, dynamic>.from(value) : {},
                );
                error = null;
                final result = _ack?.result(current);
                if (result != null && _pending?.isCompleted == false) {
                  lastCommandStatus = result;
                  _pending!.complete();
                }
              } catch (e) {
                error = e.toString();
                if (_pending?.isCompleted == false) _pending!.completeError(e);
              }
              _notify();
            },
            onError: (Object e) {
              final message = e.toString().toLowerCase();
              if (message.contains('permission')) {
                _handleAccessRevoked();
                return;
              }
              error = 'Gagal membaca telemetry: $e';
              connected = false;
              if (_pending?.isCompleted == false) _pending!.completeError(e);
              _notify();
            },
          ),
    );
    _clock = Timer.periodic(const Duration(seconds: 5), (_) => _notify());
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
      throw StateError('ESP32 offline atau telemetry lebih dari 30 detik.');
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
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
    authorized = connected = false;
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
