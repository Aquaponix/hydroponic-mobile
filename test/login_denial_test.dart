import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iot_hidroponik_app/controllers/app_controller.dart';
import 'package:iot_hidroponik_app/screens/home.dart';
import 'package:iot_hidroponik_app/screens/login_screen.dart';
import 'package:iot_hidroponik_app/theme/app_theme.dart';

void main() {
  testWidgets(
    'Denied email stays on login with readable feedback in both themes',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final controller = AppController()
        ..deniedEmail = 'anggota.kelompok@example.com';
      addTearDown(controller.dispose);
      for (final dark in [false, true]) {
        await tester.pumpWidget(
          MaterialApp(theme: AppTheme.build(dark), home: Home(controller)),
        );
        await tester.pumpAndSettle();
        expect(find.byType(LoginScreen), findsOneWidget);
        expect(find.text('Masuk dengan Google'), findsOneWidget);
        expect(
          find.textContaining(
            'Email anggota.kelompok@example.com belum memiliki izin akses.',
          ),
          findsOneWidget,
        );
        expect(find.text('Ganti Akun Google'), findsNothing);
        expect(
          tester.getTopLeft(find.textContaining('Email anggota.kelompok')).dy,
          greaterThan(
            tester.getBottomLeft(find.text('Masuk dengan Google')).dy,
          ),
        );
        expect(tester.takeException(), isNull);
      }
    },
  );
  testWidgets(
    'Login retry is enabled after denial and disabled while signing in',
    (tester) async {
      var attempts = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: LoginScreen(
            onDemo: () {},
            onLogin: () {
              attempts++;
            },
            error: 'Email belum memiliki izin akses.',
          ),
        ),
      );
      await tester.tap(find.text('Masuk dengan Google'));
      expect(attempts, 1);
      await tester.pumpWidget(
        MaterialApp(
          home: LoginScreen(
            onDemo: () {},
            onLogin: () {
              attempts++;
            },
            busy: true,
          ),
        ),
      );
      await tester.tap(find.text('Masuk dengan Google'));
      expect(attempts, 1);
      expect(find.text('Email belum memiliki izin akses.'), findsNothing);
    },
  );
}
