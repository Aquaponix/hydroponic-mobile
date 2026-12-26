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
  Widget build(BuildContext context) {
    final st = c.service.current.state;
    final dftAutoRest =
        c.online &&
        !c.pump &&
        st != 'PAUSED R5' &&
        st != 'CAL HOLD' &&
        !st.startsWith('TEST');
    return Form(
      key: formKey,
      child: ListView(
        key: const PageStorageKey('controls'),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.all(16),
        children: [
          HydroCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: CardHeading(
                        'Pompa Sirkulasi (Relay 5)',
                        icon: Icons.water_drop_rounded,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Switch(
                      value: c.pump,
                      onChanged: c.busy || !c.online
                          ? null
                          : (v) async {
                              await c.setPump(v);
                              if (context.mounted) {
                                showActionSnackBar(
                                  context,
                                  c.status,
                                  isError: !c.lastCommandSucceeded,
                                );
                              }
                            },
                      thumbIcon: WidgetStatePropertyAll(
                        Icon(
                          Icons.power_settings_new_rounded,
                          size: 16,
                          color: green(context),
                        ),
                      ),
                    ),
                  ],
                ),
                Divider(height: 24, color: border(context)),
                Row(
                  children: [
                    Icon(
                      c.pump
                          ? Icons.check_circle_rounded
                          : dftAutoRest
                          ? Icons.schedule_rounded
                          : Icons.pause_circle_rounded,
                      color: c.pump
                          ? green(context)
                          : dftAutoRest
                          ? infoBlue(context)
                          : muted(context),
                      size: 18,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        c.pump
                            ? 'Relay 5 Aktif'
                            : dftAutoRest
                            ? 'Relay 5 Jeda Otomatis (Siklus DFT)'
                            : 'Relay 5 Nonaktif',
                        style: TextStyle(
                          color: c.pump
                              ? green(context)
                              : dftAutoRest
                              ? infoBlue(context)
                              : muted(context),
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _Help(
                  'Siklus DFT: Siang 15 mnt ON / 15 mnt OFF · Malam 15 mnt ON / 45 mnt OFF',
                  Icons.info_rounded,
                  muted(context),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: c.busy || !c.online
                            ? null
                            : () async {
                                await c.setPump(true);
                                if (context.mounted) {
                                  showActionSnackBar(
                                    context,
                                    c.status,
                                    isError: !c.lastCommandSucceeded,
                                  );
                                }
                              },
                        icon: Icon(
                          Icons.play_arrow_rounded,
                          size: 18,
                          color: green(context),
                        ),
                        label: Text(
                          'Emergency ON',
                          style: TextStyle(
                            color: green(context),
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                            color: green(context).withValues(alpha: .5),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 11,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: c.busy || !c.online
                            ? null
                            : () async {
                                await c.setPump(false);
                                if (context.mounted) {
                                  showActionSnackBar(
                                    context,
                                    c.status,
                                    isError: !c.lastCommandSucceeded,
                                  );
                                }
                              },
                        icon: Icon(
                          Icons.power_off_rounded,
                          size: 18,
                          color: danger(context),
                        ),
                        label: Text(
                          'Emergency OFF',
                          style: TextStyle(
                            color: danger(context),
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                            color: danger(context).withValues(alpha: .5),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 11,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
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
                icon: Icons.tune_rounded,
              ),
              Divider(height: 26, color: border(context)),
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
              const SizedBox(height: 10),
              _Help(
                'Rentang presisi: ${(c.ph - 0.20).toStringAsFixed(2)}–${(c.ph + 0.20).toStringAsFixed(2)} pH',
                Icons.info_rounded,
                infoBlue(context),
              ),
              Divider(height: 32, color: border(context)),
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
              const SizedBox(height: 10),
              _Help(
                'Dosing halus hingga ${(c.tds - 50).round()}–${c.tds.round()} ppm · Prioritas TDS lalu pH',
                Icons.info_rounded,
                infoBlue(context),
              ),
              if (c.tds > 1000) ...[
                const SizedBox(height: 12),
                InfoBanner(
                  'Sensor SEN0244 optimal di 0–1000 ppm. Dosing otomatis tetap mengejar target ini (prioritas TDS lalu pH), namun akurasi di atas 1000 ppm dapat berkurang.',
                  icon: Icons.warning_amber_rounded,
                  color: warning(context),
                ),
              ],
              const SizedBox(height: 22),
              PrimaryAction(
                'Simpan Target ke ESP32',
                icon: Icons.send_rounded,
                loading: c.busy,
                onPressed: c.busy || !c.online
                    ? null
                    : () async {
                        if (formKey.currentState!.validate()) {
                          FocusScope.of(context).unfocus();
                          await c.targets();
                          if (context.mounted) {
                            showActionSnackBar(
                              context,
                              c.status,
                              isError: !c.lastCommandSucceeded,
                            );
                          }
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
              const CardHeading(
                'Uji Manual Pompa (2 Detik)',
                icon: Icons.play_circle_rounded,
              ),
              const SizedBox(height: 8),
              for (int i = 0; i < 5; i++) ...[
                if (i > 0) Divider(color: border(context), height: 1),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Pompa ${AppController.pumpNames[i]} (R${i + 1})',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: c.busy || c.isTestingPump || !c.online
                            ? null
                            : () async {
                                await c.test(i + 1);
                                if (context.mounted) {
                                  showActionSnackBar(
                                    context,
                                    c.status,
                                    isError: !c.lastCommandSucceeded,
                                  );
                                }
                              },
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          side: BorderSide(color: border(context)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.play_arrow_rounded,
                              color: green(context),
                              size: 18,
                            ),
                            const SizedBox(width: 2),
                            Text(
                              c.activeRelay == i + 1
                                  ? '${c.seconds} detik'
                                  : 'Test 2 detik',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                fontFeatures: tabularFigures,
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
      ],
    ),
  );
  }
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
      Icon(icon, color: color, size: 17),
      const SizedBox(width: 6),
      Expanded(
        child: Text(
          text,
          style: TextStyle(fontSize: 12, color: muted(context), height: 1.5),
        ),
      ),
    ],
  );
}
