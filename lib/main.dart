import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'firebase_options.dart';
import 'services/fcm_service.dart';
import 'services/firebase_telemetry_service.dart';

import 'controllers/app_controller.dart';
import 'theme/app_theme.dart';
import 'screens/home.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    final service = FirebaseTelemetryService(
      auth: FirebaseAuth.instance,
      database: FirebaseDatabase.instance,
    );
    final pushNotifications = FcmService(
      messaging: FirebaseMessaging.instance,
      database: FirebaseDatabase.instance,
    );
    try {
      await pushNotifications.initialize();
    } catch (_) {
      // Allow the app to launch normally even if FCM setup fails temporarily.
    }
    runApp(MyApp(service: service, pushNotifications: pushNotifications));
  } catch (e) {
    runApp(
      MaterialApp(
        home: Scaffold(
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Firebase tidak dapat dimulai: $e'),
            ),
          ),
        ),
      ),
    );
  }
}

class MyApp extends StatefulWidget {
  final FirebaseTelemetryService? service;
  final PushNotificationService? pushNotifications;
  const MyApp({super.key, this.service, this.pushNotifications});
  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  late final AppController controller;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    controller = AppController(
      service: widget.service,
      pushNotifications: widget.pushNotifications,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      controller.setAppLifecycleState(true);
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      controller.setAppLifecycleState(false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Hidroponik Pintar',
      theme: AppTheme.build(false),
      darkTheme: AppTheme.build(true),
      themeMode: controller.dark ? ThemeMode.dark : ThemeMode.light,
      home: Home(controller),
    ),
  );
}
