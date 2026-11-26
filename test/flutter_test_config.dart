import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/package_info'),
          (_) async => <String, dynamic>{
            'appName': 'Hidroponik Pintar',
            'packageName': 'com.example.iot_hidroponik_app',
            'version': '0.0.0',
            'buildNumber': '0',
            'buildSignature': '',
          },
        );
  });
  await testMain();
}
