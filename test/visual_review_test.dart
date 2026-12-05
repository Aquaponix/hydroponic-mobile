import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iot_hidroponik_app/controllers/app_controller.dart';
import 'package:iot_hidroponik_app/screens/home.dart';
import 'package:iot_hidroponik_app/screens/login_screen.dart';
import 'package:iot_hidroponik_app/theme/app_theme.dart';

void main() {
  testWidgets('Capture seven screens for visual review', (tester) async {
    final font = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter.ttf'));
    await font.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final c = AppController();
    final key = GlobalKey();
    await tester.pumpWidget(
      ListenableBuilder(
        listenable: c,
        builder: (context, _) => MaterialApp(
          theme: AppTheme.build(c.dark),
          home: RepaintBoundary(key: key, child: Home(c)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> shot(String name, double height) async {
      tester.view.physicalSize = Size(390, height);
      await tester.pumpAndSettle();
      for (final element in find.byType(Image).evaluate()) {
        final provider = (element.widget as Image).image;
        Object? loadingError;
        await tester.runAsync(
          () => precacheImage(
            provider,
            element,
            onError: (error, stack) => loadingError = error,
          ),
        );
        expect(loadingError, isNull);
      }
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      if (const bool.fromEnvironment('CAPTURE_UI')) {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 2);
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          final out = Directory(
            const String.fromEnvironment(
              'UI_OUTPUT',
              defaultValue: 'build/ui-review',
            ),
          );
          await out.create(recursive: true);
          await File('${out.path}/$name.png')
              .writeAsBytes(data!.buffer.asUint8List());
          image.dispose();
        });
      }
    }

    await shot('01-login', 844);
    await tester.tap(find.text('Jelajahi Simulasi'));
    await tester.pumpAndSettle();
    await shot('02-dashboard', 1200);
    await tester.tap(find.text('Kontrol').last);
    await shot('03-kontrol', 1500);
    await tester.tap(find.text('Kalibrasi').last);
    await shot('04-kalibrasi-sensor', 1750);
    await tester.tap(find.text('Pompa (Dosing)'));
    await shot('05-kalibrasi-pompa', 1500);
    await tester.tap(find.text('Riwayat').last);
    await shot('06-riwayat', 2100);
    await tester.tap(find.byTooltip('Profil'));
    await shot('07-profil', 1300);
    c.dark = true;
    c.refresh();
    await shot('08-profil-dark', 1300);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Beranda').last);
    await shot('09-dashboard-dark', 1200);
    await tester.tap(find.text('Kontrol').last);
    await shot('10-kontrol-dark', 1500);
    await tester.tap(find.text('Kalibrasi').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sensor (pH & TDS)'));
    await shot('11-kalibrasi-sensor-dark', 1750);
    await tester.tap(find.text('Pompa (Dosing)'));
    await shot('12-kalibrasi-pompa-dark', 1500);
    await tester.tap(find.text('Riwayat').last);
    await shot('13-riwayat-dark', 2100);
    await tester.tap(find.byTooltip('Profil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keluar dari Akun'));
    await shot('14-login-dark', 844);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(false),
        home: LoginScreen(
          onDemo: () {},
          onLogin: () {},
          error: 'Email demo@example.com belum memiliki izin akses. Gunakan akun Google yang terdaftar atau hubungi pengelola.',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
