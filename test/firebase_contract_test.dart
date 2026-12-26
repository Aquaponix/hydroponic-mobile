import 'package:flutter_test/flutter_test.dart';
import 'package:iot_hidroponik_app/models/telemetry.dart';

void main() {
  test('Missing and invalid sensor values stay absent, never become zero', () {
    final empty = Telemetry.fromJson({});
    expect(empty.ph, isNull);
    expect(empty.tds, isNull);
    final snapshot = Telemetry.fromJson({
      'ph_ok': false,
      'ph': 7,
      'tds_ok': true,
      'tds': 707,
      'extra': true,
    });
    expect(snapshot.ph, isNull);
    expect(snapshot.tds, 707.0);
  });
  test('Online requires recent timestamp, including bounded future skew', () {
    final t = Telemetry.fromJson({'ts': 100000});
    expect(t.isFresh(100000 + Telemetry.freshWindowMs - 1), isTrue);
    expect(t.isFresh(100000 + Telemetry.freshWindowMs), isFalse);
    expect(t.isFresh(100000 - Telemetry.maxFutureSkewMs), isTrue);
    expect(t.isFresh(100000 - Telemetry.maxFutureSkewMs - 1), isFalse);
    expect(t.ageSeconds(100000 + 7500), 7);
    expect(t.ageSeconds(99000), 0);
    expect(Telemetry.fromJson({}).isFresh(100000), isFalse);
    expect(Telemetry.fromJson({}).ageSeconds(100000), isNull);
  });
  test(
    'A matching command, increasing sequence and same boot are required',
    () {
      const ack = CommandAcknowledgement(12, 4, 'TEST:1');
      Telemetry snapshot(
        int boot,
        int sequence,
        String command,
        String status,
      ) => Telemetry.fromJson({
        'boot_id': boot,
        'cmd_seq': sequence,
        'last_cmd': command,
        'cmd_status': status,
      });
      expect(ack.result(snapshot(12, 4, 'TEST:1', 'Berhasil')), isNull);
      expect(ack.result(snapshot(12, 5, 'SETPH:6', 'Berhasil')), isNull);
      expect(
        ack.result(snapshot(12, 5, 'TEST:1', 'Berhasil: test')),
        'Berhasil: test',
      );
      expect(
        () => ack.result(snapshot(13, 5, 'TEST:1', 'Berhasil')),
        throwsStateError,
      );
      for (final status in [
        'Ditolak: sibuk',
        'Gagal: NVS',
        'Dibatalkan: restart',
      ]) {
        expect(
          () => ack.result(snapshot(12, 5, 'TEST:1', status)),
          throwsStateError,
        );
      }
    },
  );
}
