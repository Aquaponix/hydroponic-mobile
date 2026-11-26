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
  final FirebaseAuth auth;
  final FirebaseDatabase database;
  FirebaseTelemetryService({required this.auth, required this.database});
  @override
  Telemetry current = Telemetry.fromJson({});
  bool authorized = false, connected = false;
  String? error;
  String lastCommandStatus = '';
  int offsetMs = 0;
  final List<StreamSubscription<DatabaseEvent>> _subscriptions = [];
  Timer? _clock;
  Completer<void>? _pending;
  CommandAcknowledgement? _ack;
  bool _googleInitialized = false;
  String get email => auth.currentUser?.email ?? '';
  String get userName => auth.currentUser?.displayName ?? email;
  bool get online =>
      authorized &&
      connected &&
      current.raw['cloud_ready'] == true &&
      current.isFresh(DateTime.now().millisecondsSinceEpoch + offsetMs);

  Future<void> signIn() async {
    if (!_googleInitialized) {
      await GoogleSignIn.instance.initialize();
      _googleInitialized = true;
    }
    final GoogleSignInAccount account;
    try {
      account = await GoogleSignIn.instance.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw StateError(
          'Login dibatalkan. Silakan pilih akun Google untuk masuk.',
        );
      }
      throw StateError(
        'Login Google belum berhasil (${e.code.name}). Periksa koneksi dan konfigurasi akun.',
      );
    }
    final token = account.authentication.idToken;
    if (token == null) {
      throw StateError('Google tidak mengembalikan token login.');
    }
    await auth.signInWithCredential(
      GoogleAuthProvider.credential(idToken: token),
    );
    await restore();
  }

  Future<void> restore() async {
    await _stop();
    final user = auth.currentUser;
    if (user == null) return;
    if (!user.emailVerified) {
      notifyListeners();
      return;
    }
    final allowed = await database.ref('allowed_users/${user.uid}').get();
    authorized = allowed.value == true;
    if (!authorized) {
      notifyListeners();
      return;
    }
    _subscriptions.add(
      database.ref('.info/connected').onValue.listen((event) {
        connected = event.snapshot.value == true;
        notifyListeners();
      }),
    );
    _subscriptions.add(
      database.ref('.info/serverTimeOffset').onValue.listen((event) {
        offsetMs = (event.snapshot.value as num?)?.toInt() ?? 0;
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
              notifyListeners();
            },
            onError: (Object e) {
              error = 'Gagal membaca telemetry: $e';
              connected = false;
              if (_pending?.isCompleted == false) _pending!.completeError(e);
              notifyListeners();
            },
          ),
    );
    _clock = Timer.periodic(
      const Duration(seconds: 5),
      (_) => notifyListeners(),
    );
    notifyListeners();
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

  Future<List<Map<String, dynamic>>> history(Duration range) async {
    if (!authorized) throw StateError('Akses belum diberikan.');
    final end = DateTime.now().millisecondsSinceEpoch + offsetMs;
    final start = end - range.inMilliseconds;
    final rows = <Map<String, dynamic>>[];
    final seen = <String>{};
    num cursor = start;
    String? key;
    while (true) {
      Query query = database.ref('hidroponik/history').orderByChild('ts');
      query = key == null
          ? query.startAt(cursor)
          : query.startAfter(cursor, key: key);
      final page = await query.endAt(end).limitToFirst(500).get();
      final children = page.children.toList();
      for (final child in children) {
        if (child.value is! Map) continue;
        final row = Map<String, dynamic>.from(child.value as Map);
        final id = row['event_id'] as String? ?? child.key!;
        if (seen.add(id)) rows.add(row);
      }
      if (children.length < 500) break;
      cursor = (children.last.value as Map)['ts'] as num;
      key = children.last.key;
    }
    rows.sort((a, b) => (a['ts'] as num).compareTo(b['ts'] as num));
    return rows;
  }

  Future<void> signOut() async {
    await _stop();
    await auth.signOut();
    if (_googleInitialized) await GoogleSignIn.instance.signOut();
    notifyListeners();
  }

  Future<void> _stop() async {
    _clock?.cancel();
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
    unawaited(_stop());
    super.dispose();
  }
}
