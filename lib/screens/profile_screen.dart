import 'package:flutter/material.dart';

import '../controllers/app_controller.dart';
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
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      toolbarHeight: 70,
      leadingWidth: 65,
      leading: Padding(
        padding: const EdgeInsets.only(left: 16),
        child: Center(
          child: SizedBox.square(
            dimension: 44,
            child: IconButton.outlined(
              style: IconButton.styleFrom(
                side: BorderSide(color: border(context)),
              ),
              tooltip: 'Kembali',
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back),
            ),
          ),
        ),
      ),
      title: const Text(
        'Profil & Pengaturan',
        style: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w700,
          letterSpacing: -.5,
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
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -.6,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                c.live ? c.firebase!.email : 'Akun Google belum terhubung',
                textAlign: TextAlign.center,
                style: TextStyle(color: muted(context), fontSize: 12),
              ),
              gap,
              StatusBadge(
                c.live ? 'Operator terdaftar' : 'Pratinjau Akun',
                neutral: true,
                icon: Icons.lock_outline,
              ),
            ],
          ),
        ),
        gap,
        HydroCard(
          child: Column(
            children: [
              const CardHeading('Tampilan & Notifikasi', icon: Icons.tune),
              Divider(height: 28, color: border(context)),
              _Setting(
                icon: Icons.dark_mode_outlined,
                title: 'Mode Gelap',
                subtitle: 'Beralih ke tampilan latar gelap',
                value: c.dark,
                onChanged: (v) {
                  c.dark = v;
                  c.refresh();
                },
              ),
              Divider(height: 28, color: border(context)),
              _Setting(
                icon: Icons.notifications_active_outlined,
                title: 'Notifikasi Sensor',
                subtitle: 'Preferensi peringatan pH atau TDS pada sesi demo',
                value: c.notifications,
                onChanged: (v) {
                  c.notifications = v;
                  c.refresh();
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
                Icons.menu_book_outlined,
                'Panduan Kalibrasi & Dosing',
                'Buffer pH 7.00, 4.01 dan TDS 707 ppm',
                'Panduan Kalibrasi',
                'Bilas probe sebelum berpindah larutan. Kalibrasi pH dengan buffer 7.00 lalu 4.01. Untuk TDS, gunakan larutan dengan nilai ppm yang diketahui. Uji pompa dengan gelas ukur dan masukkan volume aktual.',
              ),
              Divider(height: 1, color: border(context)),
              _link(
                context,
                Icons.shield_outlined,
                'Kebijakan Privasi & Izin',
                c.live
                    ? 'Autentikasi dan data perangkat di Firebase'
                    : 'Penggunaan data pada mode simulasi',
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
              const CardHeading('Info Perangkat', icon: Icons.memory),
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
                  neutral: !c.online,
                ),
              ),
              DetailRow(
                'Firebase',
                StatusBadge(
                  c.live ? 'hidroponik-iot-2026' : 'Mode demo',
                  neutral: true,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.red.withValues(alpha: .07),
            foregroundColor: const Color(0xFFDC2626),
            side: BorderSide(color: Colors.red.withValues(alpha: .35)),
            padding: const EdgeInsets.symmetric(vertical: 17),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          onPressed: c.busy ? null : onLogout,
          icon: const Icon(Icons.logout),
          label: const Text(
            'Keluar dari Akun',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
        ),
        gap,
        Text(
          'Versi Aplikasi 1.0.0 • Hidroponik Pintar IoT',
          textAlign: TextAlign.center,
          style: TextStyle(color: muted(context), fontSize: 11),
        ),
      ],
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
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: muted(context),
                    fontSize: 11,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: muted(context)),
        ],
      ),
    ),
  );
}

class _Setting extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _Setting({
    required this.icon,
    required this.title,
    required this.subtitle,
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
            const SizedBox(height: 5),
            Text(
              subtitle,
              style: TextStyle(
                color: muted(context),
                fontSize: 11,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
      Switch(value: value, onChanged: onChanged),
    ],
  );
}
