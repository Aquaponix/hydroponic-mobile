import 'package:flutter/material.dart';

import '../controllers/app_controller.dart';
import '../widgets/hydro_widgets.dart';

class ControlScreen extends StatefulWidget {
  final AppController c;
  const ControlScreen({super.key, required this.c});
  @override
  State<ControlScreen> createState() => _ControlScreenState();
}

class _ControlScreenState extends State<ControlScreen> {
  final formKey = GlobalKey<FormState>();
  AppController get c => widget.c;
  void update(VoidCallback change) {
    change();
    c.refresh();
  }

  @override
  Widget build(BuildContext context) => Form(
    key: formKey,
    child: ListView(
      key: const PageStorageKey('controls'),
      padding: const EdgeInsets.all(16),
      children: [
        HydroCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: [
              Icon(Icons.circle, size: 8, color: green(context)),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'ESP32-WROOM-32U',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                ),
              ),
              StatusBadge(c.connectionLabel, neutral: !c.online),
            ],
          ),
        ),
        gap,
        HydroCard(
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Pompa Sirkulasi (Relay 5)',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Sirkulasi tandon ke paralon\n24 jam / manual',
                          style: TextStyle(
                            color: muted(context),
                            fontSize: 12,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: c.pump,
                    onChanged: c.busy || !c.online ? null : c.setPump,
                    thumbIcon: WidgetStatePropertyAll(
                      Icon(
                        Icons.power_settings_new,
                        size: 16,
                        color: green(context),
                      ),
                    ),
                  ),
                ],
              ),
              Divider(height: 28, color: border(context)),
              Row(
                children: [
                  Icon(
                    c.pump
                        ? Icons.check_circle_outline
                        : Icons.pause_circle_outline,
                    color: green(context),
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Relay 5 ${c.pump ? 'Aktif' : 'Nonaktif'}',
                      style: TextStyle(
                        color: green(context),
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        gap,
        HydroCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CardHeading(
                'Pengaturan Setpoint Target',
                subtitle: 'Logika dosing otomatis Fuzzy Sugeno',
                trailing: Icon(Icons.tune, color: Color(0xFF64748B)),
              ),
              Divider(height: 30, color: border(context)),
              NumberControl(
                label: 'Target pH',
                value: c.ph,
                min: 4.5,
                max: 7.5,
                step: .05,
                onChanged: (v) => update(() => c.ph = v),
                slider: true,
                unit: 'pH',
              ),
              const SizedBox(height: 12),
              _Help(
                'Zona ideal nutrisi: 5.65–6.35 pH',
                Icons.info_outline,
                Colors.blue,
              ),
              Divider(height: 36, color: border(context)),
              NumberControl(
                label: 'Target TDS',
                value: c.tds,
                min: 300,
                max: 2500,
                step: 10,
                onChanged: (v) => update(() => c.tds = v),
                slider: true,
                unit: 'ppm',
              ),
              const SizedBox(height: 12),
              _Help(
                'Dosing nutrisi otomatis mengikuti target pada ESP32.',
                Icons.bolt,
                Colors.orange,
              ),
              const SizedBox(height: 24),
              PrimaryAction(
                'Simpan Target ke ESP32',
                icon: Icons.send_outlined,
                onPressed: c.busy || !c.online
                    ? null
                    : () {
                        if (formKey.currentState!.validate()) {
                          FocusScope.of(context).unfocus();
                          c.targets();
                        }
                      },
              ),
            ],
          ),
        ),
        gap,
        HydroCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CardHeading('Uji Manual Pompa (2 Detik)'),
              gap,
              SoftBox(
                child: Text(
                  'Menyalakan relay selama 2 detik untuk priming selang atau cek mekanik pompa.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    color: muted(context),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              for (int i = 0; i < 5; i++) ...[
                if (i > 0) Divider(color: border(context), height: 1),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Pompa ${AppController.pumpNames[i]} (R${i + 1})',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              [
                                'Peristaltik · Basa',
                                'Peristaltik · Asam',
                                'AB Mix · Stok A',
                                'AB Mix · Stok B',
                                'Submersible AC Pump',
                              ][i],
                              style: TextStyle(
                                color: muted(context),
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      OutlinedButton(
                        onPressed: c.busy || !c.online
                            ? null
                            : () => c.test(i + 1),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          side: BorderSide(color: border(context)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.play_arrow_outlined,
                              color: green(context),
                              size: 16,
                            ),
                            Text(
                              c.activeRelay == i + 1
                                  ? '${c.seconds} dtk'
                                  : 'Test 2 dtk',
                              style: TextStyle(
                                fontSize: 11,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        gap,
        InfoBanner(c.status),
        gap,
        Text(
          c.live
              ? 'Firebase • Perintah menunggu konfirmasi ESP32'
              : 'Sistem Hidroponik • Mode simulasi',
          textAlign: TextAlign.center,
          style: TextStyle(color: muted(context), fontSize: 11),
        ),
      ],
    ),
  );
}

class _Help extends StatelessWidget {
  final String text;
  final IconData icon;
  final Color color;
  const _Help(this.text, this.icon, this.color);
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, color: color, size: 16),
      const SizedBox(width: 6),
      Expanded(
        child: Text(
          text,
          style: TextStyle(fontSize: 11, color: muted(context), height: 1.5),
        ),
      ),
    ],
  );
}
