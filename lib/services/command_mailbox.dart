import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

// REST compare-and-set avoids the SDK replaying an offline pump command later.
Future<void> claimCommand(
  Uri databaseUrl,
  String idToken,
  String command, {
  http.Client? client,
}) async {
  final transport = client ?? http.Client();
  final uri = databaseUrl.replace(
    path: '/hidroponik/command.json',
    queryParameters: {'auth': idToken},
  );
  try {
    final snapshot = await transport
        .get(uri, headers: {'X-Firebase-ETag': 'true'})
        .timeout(const Duration(seconds: 5));
    if (snapshot.statusCode != 200) {
      throw StateError(
        'Tidak dapat membaca antrean perintah (${snapshot.statusCode}).',
      );
    }
    final value = jsonDecode(snapshot.body);
    if (value != null && value != '') {
      throw StateError('Ada perintah lain di antrean ESP32.');
    }
    final etag = snapshot.headers['etag'];
    if (etag == null) {
      throw StateError('Firebase tidak mengembalikan versi antrean.');
    }
    final response = await transport
        .put(
          uri,
          headers: {'if-match': etag, 'content-type': 'application/json'},
          body: jsonEncode(command),
        )
        .timeout(const Duration(seconds: 5));
    if (response.statusCode == 412) {
      throw StateError(
        'Operator lain mengubah antrean. Perintah tidak dikirim.',
      );
    }
    if (response.statusCode != 200) {
      throw StateError(
        'Perintah belum dikonfirmasi server (${response.statusCode}). Periksa alat sebelum mengulang.',
      );
    }
  } on StateError {
    rethrow;
  } catch (_) {
    // Transport errors can include the token-bearing URL; never show it in UI/logs.
    throw StateError(
      'Koneksi perintah gagal atau timeout. Periksa alat sebelum mengulang.',
    );
  } finally {
    if (client == null) transport.close();
  }
}
