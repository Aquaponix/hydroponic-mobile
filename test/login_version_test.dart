import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iot_hidroponik_app/widgets/app_version_text.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:iot_hidroponik_app/screens/login_screen.dart';

void main() {
  testWidgets('Version remains visible when the native plugin is unavailable', (
    tester,
  ) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    const channel = MethodChannel('dev.fluttercommunity.plus/package_info');
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => throw MissingPluginException(),
    );
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      final asset = utf8.decode(message!.buffer.asUint8List());
      if (asset == 'pubspec.yaml') {
        return ByteData.sublistView(
          Uint8List.fromList(utf8.encode('version: 9.8.7+11\n')),
        );
      }
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      messenger.setMockMessageHandler('flutter/assets', null);
      rootBundle.evict('pubspec.yaml');
    });
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: AppVersionText())),
    );
    await tester.pumpAndSettle();
    expect(find.text('v9.8.7'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Login shows the installed version without backend labels', (
    tester,
  ) async {
    PackageInfo.setMockInitialValues(
      appName: 'Hidroponik Pintar',
      packageName: 'com.example.iot_hidroponik_app',
      version: '2.3.4',
      buildNumber: '27',
      buildSignature: '',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(onDemo: () {}, onLogin: () {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('v2.3.4'), findsOneWidget);
    expect(find.textContaining('Firebase Android'), findsNothing);
    expect(find.textContaining('v1.0.0'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
