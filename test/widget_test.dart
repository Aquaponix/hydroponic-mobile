import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iot_hidroponik_app/main.dart';
import 'package:iot_hidroponik_app/controllers/app_controller.dart';
import 'package:iot_hidroponik_app/services/telemetry_service.dart';

void main() {
  test('Target commands match firmware', () async {
    final service = MockTelemetryService();
    final c = AppController(service: service);
    c.ph = 6.25;
    c.tds = 1200;
    await c.targets();
    expect(service.commands, ['SETPH:6.25', 'SETTDS:1200']);
  });
  testWidgets('Seven screens render at 390px in light and dark', (
    tester,
  ) async {
    final font = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter.ttf'));
    await font.load();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jelajahi Simulasi'));
    await tester.pumpAndSettle();
    for (int theme = 0; theme < 2; theme++) {
      for (final label in ['Kontrol', 'Kalibrasi', 'Riwayat', 'Beranda']) {
        await tester.tap(find.text(label).last);
        await tester.pumpAndSettle();
        if (label == 'Kalibrasi') {
          await tester.tap(find.text('Sensor (pH & TDS)'));
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
        for (int i = 0; i < 4; i++) {
          await tester.drag(find.byType(ListView).first, const Offset(0, -450));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
        await tester.drag(find.byType(ListView).first, const Offset(0, 3000));
        await tester.pumpAndSettle();
        if (label == 'Kalibrasi') {
          await tester.tap(find.text('Pompa (Dosing)'));
          await tester.pumpAndSettle();
          for (int i = 0; i < 4; i++) {
            await tester.drag(
              find.byType(ListView).first,
              const Offset(0, -350),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
        }
      }
      await tester.tap(find.byTooltip('Profil'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();
    }
  });
}
