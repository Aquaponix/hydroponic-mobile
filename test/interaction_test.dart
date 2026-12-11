import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iot_hidroponik_app/controllers/app_controller.dart';
import 'package:iot_hidroponik_app/models/telemetry.dart';
import 'package:iot_hidroponik_app/screens/home.dart';
import 'package:iot_hidroponik_app/services/telemetry_service.dart';
import 'package:iot_hidroponik_app/theme/app_theme.dart';

class ControlledService implements TelemetryService {
  final commands = <String>[];
  final pending = <Completer<void>>[];
  @override
  Telemetry get current => const Telemetry();
  @override
  Future<void> send(String command) {
    commands.add(command);
    final completion = Completer<void>();
    pending.add(completion);
    return completion.future;
  }
}

void main() {
  test(
    'Saving retains the submitted targets while fields are edited',
    () async {
      final service = ControlledService();
      final c = AppController(service: service)..ph = 6.25;
      c.tds = 1200;
      final save = c.targets();
      c.ph = 5.8;
      c.tds = 900;
      service.pending.first.complete();
      await Future<void>.delayed(Duration.zero);
      expect(service.commands, ['SETPH:6.25', 'SETTDS:1200']);
      service.pending.last.complete();
      await save;
      expect(c.savedPh, 6.25);
      expect(c.savedTds, 1200);
      c.dispose();
    },
  );

  test(
    'Failed or busy circulation commands do not change relay status',
    () async {
      final service = ControlledService();
      final c = AppController(service: service);
      final save = c.command('CALPH7');
      await c.setPump(false);
      expect(c.pump, isTrue);
      expect(service.commands, ['CALPH7']);
      service.pending.first.complete();
      await save;
      final stop = c.setPump(false);
      service.pending.last.completeError(StateError('Disconnected'));
      await stop;
      expect(c.pump, isTrue);
      expect(c.busy, isFalse);
      expect(c.status, contains('Gagal'));
      c.dispose();
    },
  );

  testWidgets('Calibration, pump countdown and logout work through the UI', (
    tester,
  ) async {
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/Inter.ttf'))).load();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final service = MockTelemetryService();
    final c = AppController(service: service)..loggedIn = true;
    await tester.pumpWidget(
      ListenableBuilder(
        listenable: c,
        builder: (context, _) =>
            MaterialApp(theme: AppTheme.build(false), home: Home(c)),
      ),
    );
    await tester.tap(find.text('Kalibrasi').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan Kalibrasi pH 7'));
    await tester.pumpAndSettle();
    expect(service.commands.last, 'CALPH7');
    expect(find.text('Kalibrasi pH 7 tersimpan'), findsAtLeastNWidgets(1));
    expect(find.byType(SnackBar), findsOneWidget);
    for (final preset in [
      '342 ppm',
      '500 ppm',
      '707 ppm',
      '1000 ppm',
      '1382 ppm',
      '1500 ppm',
    ]) {
      expect(find.text(preset), findsOneWidget);
    }
    await tester.tap(find.text('1382 ppm'));
    await tester.pump();
    await tester.tap(find.text('Simpan Kalibrasi TDS'));
    await tester.pumpAndSettle();
    expect(service.commands.last, 'CALTDS:1382');
    expect(c.tdsFactor, closeTo(1382 / 705, .0001));
    await tester.tap(find.text('1000 ppm'));
    await tester.pump();
    await tester.tap(find.text('Simpan Kalibrasi TDS'));
    await tester.pumpAndSettle();
    expect(service.commands.last, 'CALTDS:1000');
    expect(c.tdsFactor, closeTo(1000 / 705, .0001));
    await tester.tap(find.text('Pompa (Dosing)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pompa Nutrisi B (R4)').first);
    await tester.pump();
    await tester.tap(find.text('Jalankan Uji 10 Detik'));
    await tester.pump();
    expect(c.seconds, 10);
    expect(c.activeRelay, 4);
    for (var second = 0; second < 10; second++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(c.busy, isFalse);
    expect(c.activeRelay, isNull);
    expect(service.commands, ['CALPH7', 'CALTDS:1382', 'CALTDS:1000']);
    await tester.enterText(find.byType(TextField), '16');
    await tester.pump();
    await tester.tap(find.text('Simpan Kalibrasi Pompa'));
    await tester.pumpAndSettle();
    expect(c.volumes, [20, 20, 20, 16]);
    expect(
      find.textContaining('Nutrisi B tersimpan (1.25'),
      findsAtLeastNWidgets(1),
    );
    await tester.tap(find.byTooltip('Profil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keluar dari Akun'));
    await tester.pumpAndSettle();
    expect(find.text('Masuk dengan Google'), findsOneWidget);
    expect(c.loggedIn, isFalse);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });
}
