import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iot_hidroponik_app/services/command_mailbox.dart';

void main() {
  final url = Uri.parse('https://example.firebasedatabase.app');
  test('Claim uses the exact Firebase ETag and a JSON string', () async {
    final calls = <http.Request>[];
    final client = MockClient((request) async {
      calls.add(request);
      if (request.method == 'GET') {
        return http.Response('null', 200, headers: {'etag': '"v1"'});
      }
      expect(request.headers['if-match'], '"v1"');
      expect(jsonDecode(request.body), 'TEST:1');
      return http.Response('"TEST:1"', 200);
    });
    await claimCommand(url, 'test-token', 'TEST:1', client: client);
    expect(calls.map((r) => r.method), ['GET', 'PUT']);
  });
  test('Occupied mailbox never receives a write', () async {
    var writes = 0;
    final client = MockClient((request) async {
      if (request.method == 'PUT') writes++;
      return http.Response('"SETPH:6.00"', 200, headers: {'etag': '"v1"'});
    });
    await expectLater(
      claimCommand(url, 'test-token', 'TEST:1', client: client),
      throwsStateError,
    );
    expect(writes, 0);
  });
  test('A concurrent write is rejected without retrying the pump', () async {
    var writes = 0;
    final client = MockClient((request) async {
      if (request.method == 'GET') {
        return http.Response('""', 200, headers: {'etag': '"v1"'});
      }
      writes++;
      return http.Response('"TEST:2"', 412);
    });
    await expectLater(
      claimCommand(url, 'test-token', 'TEST:1', client: client),
      throwsStateError,
    );
    expect(writes, 1);
  });
  test('Transport errors do not expose the Firebase ID token', () async {
    final client = MockClient(
      (request) async => throw http.ClientException(request.url.toString()),
    );
    try {
      await claimCommand(url, 'private-test-token', 'TEST:1', client: client);
      fail('Expected failure');
    } catch (error) {
      expect(error.toString(), isNot(contains('private-test-token')));
    }
  });
}
