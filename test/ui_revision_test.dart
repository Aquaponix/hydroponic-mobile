import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iot_hidroponik_app/controllers/app_controller.dart';
import 'package:iot_hidroponik_app/screens/control_screen.dart';
import 'package:iot_hidroponik_app/screens/calibration_screen.dart';
import 'package:iot_hidroponik_app/services/telemetry_service.dart';
import 'package:iot_hidroponik_app/theme/app_theme.dart';
import 'package:iot_hidroponik_app/widgets/hydro_widgets.dart';

class DeviceController extends AppController {
  bool connected = false;
  @override
  bool get live => true;
  @override
  bool get online => connected;
}

void main() {
  Future<void> mount(
    WidgetTester tester,
    AppController c,
    Widget screen,
    double height,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(390, height);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ListenableBuilder(
        listenable: c,
        builder: (context, _) => MaterialApp(
          theme: AppTheme.build(false),
          home: Scaffold(body: screen),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Manual targets validate and retain typed decimal input', (
    tester,
  ) async {
    final service = MockTelemetryService();
    final c = AppController(service: service);
    await mount(tester, c, ControlScreen(c: c), 1400);
    final ph = find.byKey(const ValueKey('input-Target pH'));
    final tds = find.byKey(const ValueKey('input-Target TDS'));
    await tester.enterText(ph, '6,25');
    await tester.pump();
    expect(c.ph, 6.25);
    expect(tester.widget<TextFormField>(ph).controller!.text, '6,25');
    await tester.enterText(tds, '1234');
    await tester.pump();
    await tester.tap(find.text('Simpan Target ke ESP32'));
    await tester.pumpAndSettle();
    expect(service.commands, ['SETPH:6.25', 'SETTDS:1234']);
    for (final bad in ['', 'NaN', '8', '4']) {
      await tester.enterText(ph, bad);
      await tester.pump();
      await tester.tap(find.text('Simpan Target ke ESP32'));
      await tester.pumpAndSettle();
      expect(service.commands.length, 2);
    }
    await tester.enterText(ph, '6.1');
    await tester.enterText(tds, '999.5');
    await tester.pump();
    await tester.tap(find.text('Simpan Target ke ESP32'));
    await tester.pumpAndSettle();
    expect(service.commands.length, 2);
    expect(find.text('220V AC'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Calibration stays visible offline and tabs scroll with content',
    (tester) async {
      final c = DeviceController();
      await mount(tester, c, CalibrationScreen(c: c), 844);
      expect(find.text('Sensor (pH & TDS)'), findsOneWidget);
      expect(find.text('TELEMETRI MENTAH'), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(find.text('Sensor (pH & TDS)').hitTestable(), findsNothing);
      expect(find.text('Kalibrasi pH (2 Titik)').hitTestable(), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, 1200));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pompa (Dosing)'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Jalankan Uji 10 Detik'), 200);
      final run = find.widgetWithText(PrimaryAction, 'Jalankan Uji 10 Detik');
      expect(tester.widget<PrimaryAction>(run).onPressed, isNull);
      c.connected = true;
      c.refresh();
      await tester.pumpAndSettle();
      expect(tester.widget<PrimaryAction>(run).onPressed, isNull);
      c.calibrationReady = true;
      c.refresh();
      await tester.pumpAndSettle();
      expect(tester.widget<PrimaryAction>(run).onPressed, isNotNull);
      expect(tester.takeException(), isNull);
    },
  );
}
