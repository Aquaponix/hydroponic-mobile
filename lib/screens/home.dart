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
  bool _historyVisited = false;

  @override
  void initState() {
    super.initState();
    widget.c.addListener(_checkPendingNotification);
    _checkPendingNotification();
  }

  @override
  void didUpdateWidget(covariant Home oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.c != widget.c) {
      oldWidget.c.removeListener(_checkPendingNotification);
      widget.c.addListener(_checkPendingNotification);
      _checkPendingNotification();
    }
  }

  @override
  void dispose() {
    widget.c.removeListener(_checkPendingNotification);
    super.dispose();
  }

  void _checkPendingNotification() {
    final c = widget.c;
    if (!c.loggedIn || c.pendingPushMessage == null) return;
    final msg = c.consumePendingPushMessage();
    if (msg == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final target = msg.targetTabIndex;
      setState(() {
        profile = false;
        if (target != null && target >= 0 && target <= 3) {
          page = target;
          if (target == 3) _historyVisited = true;
        }
      });
      showActionSnackBar(context, msg.displaySummary);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    if (!c.loggedIn) {
      return LoginScreen(
        onDemo: () {
          setState(() {
            page = 0;
            profile = false;
            _historyVisited = false;
          });
          c.enterDemo();
        },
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
        onLogout: () async {
          await c.logout();
          if (!mounted || c.loggedIn) return;
          setState(() {
            profile = false;
            page = 0;
            _historyVisited = false;
          });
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
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -.2,
                        ),
                      ),
                      Text(
                        [
                          'Dashboard',
                          'Kontrol Alat',
                          'Kalibrasi Alat & Sensor',
                          'Riwayat & Log',
                        ][page],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: muted(context), fontSize: 12),
                      ),
                    ],
                  ),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: c.live ? () => c.syncNow(reconnect: true) : null,
                  child: StatusBadge(
                    c.connectionLabel,
                    color: c.live && !c.online ? danger(context) : null,
                    icon: c.online
                        ? Icons.wifi_rounded
                        : Icons.wifi_off_rounded,
                  ),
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
            _historyVisited
                ? FirebaseHistoryScreen(service: c.firebase!)
                : const SizedBox.shrink()
          else
            HistoryScreen(c: c),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: border(context))),
        ),
        child: NavigationBar(
          selectedIndex: page,
          onDestinationSelected: (v) => setState(() {
            page = v;
            if (v == 3) _historyVisited = true;
          }),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_rounded),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Beranda',
            ),
            NavigationDestination(
              icon: Icon(Icons.tune_rounded),
              selectedIcon: Icon(Icons.tune_rounded),
              label: 'Kontrol',
            ),
            NavigationDestination(
              icon: Icon(Icons.science_rounded),
              selectedIcon: Icon(Icons.science_rounded),
              label: 'Kalibrasi',
            ),
            NavigationDestination(
              icon: Icon(Icons.history_rounded),
              selectedIcon: Icon(Icons.history_rounded),
              label: 'Riwayat',
            ),
          ],
        ),
      ),
    );
  }
}
