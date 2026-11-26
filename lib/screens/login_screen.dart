import 'package:flutter/material.dart';

import '../widgets/hydro_widgets.dart';
import '../widgets/app_version_text.dart';

class LoginScreen extends StatelessWidget {
  final VoidCallback onDemo;
  final VoidCallback? onLogin;
  final bool busy;
  final String? error;
  const LoginScreen({
    super.key,
    required this.onDemo,
    this.onLogin,
    this.busy = false,
    this.error,
  });
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: IntrinsicHeight(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 20,
                ),
                child: Column(
                  children: [
                    const Spacer(flex: 3),
                    const HydroLogo(size: 96),
                    const SizedBox(height: 24),
                    const Text(
                      'Hidroponik Pintar',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.2,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        border: Border.all(color: border(context)),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.circle, size: 9, color: green(context)),
                          const SizedBox(width: 8),
                          Text(
                            'ESP32 IoT Platform',
                            style: TextStyle(
                              color: muted(context),
                              fontWeight: FontWeight.w500,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Pantau & kendalikan nutrisi ESP32 secara real-time dengan kendali logika cerdas Fuzzy Sugeno.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: muted(context),
                        height: 1.8,
                      ),
                    ),
                    const SizedBox(height: 30),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: busy
                            ? null
                            : onLogin ??
                                  () => showInformation(
                                    context,
                                    'Masuk dengan Google',
                                    'Firebase belum dikonfigurasi. Login Google dan pemeriksaan email terdaftar akan tersedia setelah konfigurasi akun. Untuk melihat UI sekarang, gunakan Jelajahi Simulasi.',
                                  ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Theme.of(context)
                              .colorScheme
                              .surface,
                          padding: const EdgeInsets.symmetric(vertical: 17),
                          side: BorderSide(color: border(context)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const GoogleMark(),
                            const SizedBox(width: 13),
                            Text(
                              'Masuk dengan Google',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Semantics(
                          liveRegion: true,
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Theme.of(context)
                                  .colorScheme
                                  .errorContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              error!,
                              style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onErrorContainer,
                                fontSize: 13,
                                height: 1.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (busy) const LinearProgressIndicator(),
                    const SizedBox(height: 12),
                    Text(
                      'Akses terbatas untuk email yang terdaftar.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 11, color: muted(context)),
                    ),
                    TextButton(
                      onPressed: busy ? null : onDemo,
                      child: const Text(
                        'Jelajahi Simulasi',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                    const Spacer(flex: 3),
                    const SizedBox(height: 24),
                    const AppVersionText(),
                    TextButton(
                      onPressed: busy
                          ? null
                          : onLogin ??
                                () => showInformation(
                                  context,
                                  'Izin Akses',
                                  'Hubungi pengelola sistem untuk mendaftarkan email Google Anda. Kontak admin belum dikonfigurasi.',
                                ),
                      child: Text(
                        'Butuh izin akses? Hubungi Admin ↗',
                        style: TextStyle(color: green(context), fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
