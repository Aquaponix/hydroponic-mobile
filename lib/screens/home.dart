import 'package:flutter/material.dart';

import '../controllers/app_controller.dart';
import '../widgets/hydro_widgets.dart';
import 'login_screen.dart';
import 'dashboard_screen.dart';
import 'control_screen.dart';
import 'calibration_screen.dart';
import 'history_screen.dart';
import 'firebase_history_screen.dart';
import 'profile_screen.dart';

class Home extends StatefulWidget {
  final AppController c;
  const Home(this.c, {super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int page = 0;
  bool profile = false;
  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    if (!c.loggedIn) {
      return LoginScreen(
        onDemo: c.enterDemo,
        onLogin: c.firebase == null ? null : c.login,
        busy: c.signingIn,
        error: c.deniedEmail != null
            ? 'Email ${c.deniedEmail} belum memiliki izin akses. Gunakan akun Google yang terdaftar atau hubungi pengelola.'
            : c.status.startsWith('Login gagal')
            ? c.status
            : null,
      );
    }
    if (profile) {
      return ProfileScreen(
        c: c,
        onBack: () => setState(() => profile = false),
        onLogout: () {
          setState(() {
            profile = false;
            page = 0;
          });
          c.logout();
        },
      );
    }
    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(74),
        child: SafeArea(
          bottom: false,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              border: Border(bottom: BorderSide(color: border(context))),
            ),
            child: Row(
              children: [
                const HydroLogo(),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Hidroponik Pintar',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -.6,
                        ),
                      ),
                      Text(
                        [
                          'Dashboard',
                          'Kontrol Alat',
                          'Kalibrasi Alat & Sensor',
                          'Riwayat & Log',
                        ][page],
                        style: TextStyle(color: muted(context), fontSize: 11),
                      ),
                    ],
                  ),
                ),
                StatusBadge(
                  c.connectionLabel,
                  icon: c.online ? Icons.wifi : Icons.wifi_off,
                ),
                const SizedBox(width: 5),
                IconButton(
                  padding: EdgeInsets.zero,
                  tooltip: 'Profil',
                  onPressed: () => setState(() => profile = true),
                  icon: const ProfileAvatar(),
                ),
              ],
            ),
          ),
        ),
      ),
      body: IndexedStack(
        index: page,
        children: [
          DashboardScreen(c: c),
          ControlScreen(c: c),
          CalibrationScreen(c: c),
          if (c.live)
            FirebaseHistoryScreen(service: c.firebase!)
          else
            HistoryScreen(c: c),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: border(context))),
        ),
        child: BottomNavigationBar(
          type: BottomNavigationBarType.fixed,
          currentIndex: page,
          onTap: (v) => setState(() => page = v),
          backgroundColor: Theme.of(context).colorScheme.surface,
          elevation: 0,
          selectedItemColor: green(context),
          unselectedItemColor: muted(context),
          selectedFontSize: 12,
          unselectedFontSize: 12,
          selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600),
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              activeIcon: Icon(Icons.home),
              label: 'Beranda',
            ),
            BottomNavigationBarItem(icon: Icon(Icons.tune), label: 'Kontrol'),
            BottomNavigationBarItem(
              icon: Icon(Icons.science_outlined),
              label: 'Kalibrasi',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.history),
              label: 'Riwayat',
            ),
          ],
        ),
      ),
    );
  }
}
