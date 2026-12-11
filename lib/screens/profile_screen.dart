import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../controllers/app_controller.dart';
import '../widgets/app_version_text.dart';
import '../widgets/hydro_widgets.dart';

class ProfileScreen extends StatelessWidget {
  final AppController c;
  final VoidCallback onBack, onLogout;
  const ProfileScreen({
    super.key,
    required this.c,
    required this.onBack,
    required this.onLogout,
  });
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) onBack();
    },
    child: Scaffold(
    appBar: AppBar(
      toolbarHeight: 70,
      leadingWidth: 72,
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(height: 1, color: border(context)),
      ),
      leading: Padding(
        padding: const EdgeInsets.only(left: 16),
        child: Center(
          child: SizedBox.square(
            dimension: 48,
            child: IconButton.outlined(
              style: IconButton.styleFrom(
                side: BorderSide(color: border(context)),
              ),
              tooltip: 'Kembali',
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back_rounded),
            ),
          ),
        ),
      ),
      title: const Text(
        'Profil & Pengaturan',
        style: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w700,
          letterSpacing: -.2,
        ),
      ),
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        HydroCard(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
          child: Column(
            children: [
              const ProfileAvatar(radius: 44),
              gap,
              Text(
                c.live ? c.firebase!.userName : 'Pengunjung Simulasi',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -.2,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                c.live ? c.firebase!.email : 'Akun Google belum terhubung',
                textAlign: TextAlign.center,
                style: TextStyle(color: muted(context), fontSize: 13),
              ),
              gap,
              StatusBadge(
                c.live ? 'Operator terdaftar' : 'Pratinjau Akun',
                neutral: true,
                icon: Icons.lock_rounded,
              ),
            ],
          ),
        ),
        gap,
        HydroCard(
          child: Column(
            children: [
              const CardHeading(
                'Tampilan & Notifikasi',
                icon: Icons.tune_rounded,
              ),
              Divider(height: 28, color: border(context)),
              _Setting(
                icon: Icons.dark_mode_rounded,
                title: 'Mode Gelap',
                value: c.dark,
                onChanged: (v) {
                  c.dark = v;
                  c.refresh();
                },
              ),
              Divider(height: 28, color: border(context)),
              _Setting(
                icon: Icons.notifications_rounded,
                title: 'Notifikasi Sensor',
                subtitle: c.live
                    ? (c.fcmPermissionDenied
                          ? 'Izin notifikasi sistem ditolak'
                          : c.notifications
                          ? 'Push FCM aktif'
                          : 'Push FCM nonaktif')
                    : 'Peringatan pH & TDS',
                value: c.notifications,
                onChanged: c.fcmBusy
                    ? null
                    : (v) async {
                        final applied = await c.setNotificationsEnabled(v);
                        if (!context.mounted || !c.live) return;
                        if (v && !applied) {
                          showActionSnackBar(
                            context,
                            'Izin notifikasi ditolak. Aktifkan di Pengaturan perangkat.',
                            isError: true,
                          );
                        } else {
                          showActionSnackBar(
                            context,
                            v
                                ? 'Notifikasi push FCM diaktifkan'
                                : 'Notifikasi push FCM dinonaktifkan',
                          );
                        }
                      },
              ),
            ],
          ),
        ),
        gap,
        HydroCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _link(
                context,
                Icons.menu_book_rounded,
                'Panduan Kalibrasi & Dosing',
                'Buffer pH, TDS & pompa',
                'Panduan Kalibrasi',
                'Bilas probe sebelum berpindah larutan. Kalibrasi pH dengan buffer 7.00 lalu 4.00. Untuk TDS, gunakan larutan dengan nilai ppm yang diketahui. Uji pompa dengan gelas ukur dan masukkan volume aktual.',
              ),
              Divider(height: 1, color: border(context)),
              _link(
                context,
                Icons.shield_rounded,
                'Kebijakan Privasi & Izin',
                c.live ? 'Autentikasi & data Firebase' : 'Mode simulasi lokal',
                'Data & Izin',
                c.live
                    ? 'Login menggunakan akun Google. Telemetry, riwayat, dan perintah alat disimpan di Firebase Singapore. Hanya operator dan akun perangkat yang terdaftar diizinkan oleh aturan database.'
                    : 'Mode simulasi tidak melakukan autentikasi Google atau mengirim perintah ke perangkat. Data contoh dan preferensi saat ini disimpan dalam memori sesi aplikasi.',
              ),
            ],
          ),
        ),
        gap,
        HydroCard(
          child: Column(
            children: [
              const CardHeading('Info Perangkat', icon: Icons.memory_rounded),
              gap,
              const DetailRow(
                'Unit',
                Text(
                  'ESP32-WROOM-32U',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
              DetailRow(
                'ESP32',
                StatusBadge(
                  c.live ? c.connectionLabel : 'Belum terhubung',
                  color: c.live && !c.online ? danger(context) : null,
                  neutral: !c.live,
                ),
              ),
              DetailRow(
                'Firebase',
                StatusBadge(
                  c.live
                      ? (c.firebase?.projectId ?? 'Firebase')
                      : 'Mode demo',
                  neutral: true,
                ),
              ),
              if (c.live && c.pushNotifications != null) ...[
                DetailRow(
                  'Push FCM',
                  StatusBadge(
                    c.fcmPermissionDenied
                        ? 'Perlu Izin'
                        : c.notifications
                        ? 'Aktif'
                        : 'Nonaktif',
                    color: c.fcmPermissionDenied ? warning(context) : null,
                    neutral: !c.notifications && !c.fcmPermissionDenied,
                  ),
                ),
                if (c.fcmToken != null)
                  DetailRow(
                    'Token FCM',
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        minimumSize: const Size(0, 36),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () async {
                        final token = c.fcmToken;
                        if (token == null) return;
                        await Clipboard.setData(ClipboardData(text: token));
                        if (context.mounted) {
                          showActionSnackBar(context, 'Token FCM disalin');
                        }
                      },
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: const Text(
                        'Salin',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            backgroundColor: danger(context).withValues(alpha: .08),
            foregroundColor: danger(context),
            side: BorderSide(color: danger(context).withValues(alpha: .35)),
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          onPressed: c.busy ? null : onLogout,
          icon: const Icon(Icons.logout_rounded),
          label: const Text(
            'Keluar dari Akun',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ),
        gap,
        const AppVersionText(
          prefix: 'Versi Aplikasi ',
          suffix: ' • Hidroponik Pintar IoT',
          textAlign: TextAlign.center,
        ),
      ],
    ),
  ),
  );
  Widget _link(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    String heading,
    String body,
  ) => InkWell(
    onTap: () => showInformation(context, heading, body),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          IconTile(icon),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: muted(context),
                    fontSize: 12.5,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: muted(context)),
        ],
      ),
    ),
  );
}

class _Setting extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  const _Setting({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });
  @override
  Widget build(BuildContext context) => Row(
    children: [
      IconTile(icon, color: value ? green(context) : muted(context)),
      const SizedBox(width: 11),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(
                subtitle!,
                style: TextStyle(
                  color: muted(context),
                  fontSize: 12.5,
                  height: 1.45,
                ),
              ),
            ],
          ],
        ),
      ),
      Switch(value: value, onChanged: onChanged),
    ],
  );
}
