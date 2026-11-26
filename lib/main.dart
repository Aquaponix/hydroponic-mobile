import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

import 'firebase_options.dart';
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
    final service = FirebaseTelemetryService(
      auth: FirebaseAuth.instance,
      database: FirebaseDatabase.instance,
    );
    runApp(MyApp(service: service));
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
  const MyApp({super.key, this.service});
  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final AppController controller;
  @override
  void initState() {
    super.initState();
    controller = AppController(service: widget.service);
  }

  @override
  void dispose() {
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
