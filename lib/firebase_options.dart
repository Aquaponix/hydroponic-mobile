import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return android;
    }
    throw UnsupportedError('Firebase saat ini dikonfigurasi untuk Android.');
  }

  static const android = FirebaseOptions(
    apiKey: 'AIzaSyCszFUpELKnZSpTUggVaG3Cu0T-bfNAAGo',
    appId: '1:445999836552:android:ea920e8f16f2630e559e3d',
    messagingSenderId: '445999836552',
    projectId: 'hidroponik-iot-2026',
    databaseURL: 'https://hidroponik-iot-2026-default-rtdb.asia-southeast1.firebasedatabase.app',
    storageBucket: 'hidroponik-iot-2026.firebasestorage.app',
  );
}
