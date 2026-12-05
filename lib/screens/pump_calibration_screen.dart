import 'package:flutter/material.dart';

import '../controllers/app_controller.dart';
import '../widgets/hydro_widgets.dart';

class PumpCalibrationScreen extends StatefulWidget {
  final AppController c;
  final List<Widget> leading;
  const PumpCalibrationScreen({
    super.key,
    required this.c,
    this.leading = const [],
  });
  @override
  State<PumpCalibrationScreen> createState() => _PumpCalibrationScreenState();
}

class _PumpCalibrationScreenState extends State<PumpCalibrationScreen> {
  final formKey = GlobalKey<FormState>();
  AppController get c => widget.c;

  void update(VoidCallback change) {
    change();
    c.refresh();
  }

  String _formatVolume(double? value) =>
      value == null ? '-- mL' : '${value.toStringAsFixed(0)} mL';

  String _formatFlow(double? value) =>
      value == null ? '-- mL/detik' : '${value.toStringAsFixed(2)} mL/detik';

  String _formatFactor(double? value) =>
      value == null ? '--' : '${value.toStringAsFixed(2)}×';

  @override
  Widget build(BuildContext context) {
    final selectedIdx = c.selectedPump - 1;
    final selectedName = AppController.pumpNames[selectedIdx];
    final selectedVolume = c.pumpVolume(selectedIdx);
    final selectedFlow = c.pumpFlowRate(selectedIdx);
    final selectedFactor = c.pumpFactor(selectedIdx);
    final measuredFlow = c.volume / 10;
    final testing = c.isTestingPump;
    return Form(
      key: formKey,
      child: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.all(16),
        children: [
          ...widget.leading,
          HydroCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CardHeading(
                  'Pilih Pompa & Uji 10 Detik',
                  icon: Icons.water_drop_rounded,
                  trailing: StatusBadge(
                    '${c.calibratedPumps.length}/4 Selesai',
                    neutral: c.calibratedPumps.isEmpty,
                  ),
                ),
                gap,
                for (int r = 0; r < 2; r++)
                  Padding(
                    padding: EdgeInsets.only(top: r == 0 ? 0 : 10),
                    child: Row(
                      children: [
                        for (int col = 0; col < 2; col++) ...[
                          if (col == 1) const SizedBox(width: 10),
                          Expanded(
                            child: _PumpChoice(index: r * 2 + col + 1, c: c),
                          ),
                        ],
                      ],
                    ),
                  ),
                gap,
                SoftBox(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DetailRow(
                        'Debit Saat Ini',
                        Text(
                          _formatFlow(selectedFlow),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            fontFeatures: tabularFigures,
                          ),
                        ),
                      ),
                      Text(
                        '${_formatVolume(selectedVolume)} / 10 detik • Faktor ${_formatFactor(selectedFactor)}',
                        style: TextStyle(
                          color: muted(context),
                          fontSize: 12,
                          fontFeatures: tabularFigures,
                        ),
                      ),
                    ],
                  ),
                ),
                gap,
                SoftBox(
                  child: Row(
                    children: [
                      Icon(
                        Icons.timer_rounded,
                        color: muted(context),
                        size: 26,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          timerLabel(testing ? c.seconds : 10),
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            letterSpacing: .5,
                            fontFeatures: tabularFigures,
                          ),
                        ),
                      ),
                      StatusBadge(
                        testing ? 'Menguji' : 'Siap Uji',
                        color: testing ? warning(context) : null,
                      ),
                    ],
                  ),
                ),
                gap,
                PrimaryAction(
                  'Jalankan Uji 10 Detik',
                  icon: Icons.play_arrow_rounded,
                  tonal: true,
                  loading: c.busy && !testing,
                  onPressed: c.busy || testing || !c.canCalibrate
                      ? null
                      : () async {
                          await c.test(c.selectedPump, duration: 10);
                          if (context.mounted && !c.lastCommandSucceeded) {
                            showActionSnackBar(
                              context,
                              c.status,
                              isError: true,
                            );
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
                CardHeading(
                  'Input Hasil Takaran (mL)',
                  subtitle: 'Pompa $selectedName (R${c.selectedPump})',
                  icon: Icons.straighten_rounded,
                ),
                gap,
                NumberControl(
                  label: 'Volume Terukur (mL)',
                  value: c.volume,
                  min: 1,
                  max: 150,
                  step: 1,
                  onChanged: (v) => update(() => c.volume = v),
                  unit: 'mL',
                ),
                gap,
                SoftBox(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DetailRow(
                        'Debit Terukur',
                        StatusBadge(
                          '${measuredFlow.toStringAsFixed(2)} mL/detik',
                          color: infoBlue(context),
                        ),
                      ),
                      DetailRow(
                        'Faktor Koreksi Baru',
                        StatusBadge(
                          '${safeFactor(c.volume).clamp(0.25, 4.0).toStringAsFixed(2)}×',
                          color: warning(context),
                        ),
                      ),
                    ],
                  ),
                ),
                gap,
                PrimaryAction(
                  'Simpan Kalibrasi Pompa',
                  loading: c.busy && !testing,
                  onPressed: c.busy || testing || !c.canCalibrate
                      ? null
                      : () async {
                          if (formKey.currentState!.validate()) {
                            FocusScope.of(context).unfocus();
                            await c.savePump();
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
                  'Ringkasan 4 Pompa Dosing',
                  icon: Icons.checklist_rounded,
                ),
                gap,
                for (int i = 0; i < 4; i++) ...[
                  if (i > 0) Divider(height: 12, color: border(context)),
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: c.busy || testing ? null : () => c.selectPump(i + 1),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 4,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Pompa ${AppController.pumpNames[i]} (R${i + 1})',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: i == selectedIdx
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: i == selectedIdx
                                        ? green(context)
                                        : null,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${_formatVolume(c.pumpVolume(i))} / 10 detik • Faktor ${_formatFactor(c.pumpFactor(i))}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: muted(context),
                                    fontFeatures: tabularFigures,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          StatusBadge(
                            _formatFlow(c.pumpFlowRate(i)),
                            neutral: i != selectedIdx,
                            icon: c.calibratedPumps.contains(i + 1)
                                ? Icons.check_circle_rounded
                                : null,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          gap,
          HydroCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CardHeading(
                  'Status Kalibrasi Terakhir',
                  icon: c.lastCommandSucceeded
                      ? Icons.task_alt_rounded
                      : Icons.error_rounded,
                  color: c.lastCommandSucceeded ? null : danger(context),
                ),
                gap,
                Text(
                  c.status,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PumpChoice extends StatelessWidget {
  final int index;
  final AppController c;
  const _PumpChoice({required this.index, required this.c});
  @override
  Widget build(BuildContext context) {
    final selected = c.selectedPump == index;
    final calibrated = c.calibratedPumps.contains(index);
    final flow = c.pumpFlowRate(index - 1);
    return OutlinedButton(
      onPressed: c.busy || c.isTestingPump ? null : () => c.selectPump(index),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        minimumSize: const Size(0, 74),
        backgroundColor: selected
            ? green(context).withValues(alpha: .09)
            : null,
        side: BorderSide(
          color: selected ? green(context) : border(context),
          width: selected ? 1.6 : 1,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Pompa ${AppController.pumpNames[index - 1]} (R$index)',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: selected
                        ? green(context)
                        : Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  flow == null
                      ? '-- mL/detik'
                      : '${flow.toStringAsFixed(2)} mL/detik',
                  style: TextStyle(
                    fontSize: 12,
                    color: muted(context),
                    fontFeatures: tabularFigures,
                  ),
                ),
              ],
            ),
          ),
          if (selected || calibrated) ...[
            const SizedBox(width: 4),
            Icon(
              Icons.check_circle_rounded,
              size: 18,
              color: selected
                  ? green(context)
                  : green(context).withValues(alpha: .65),
            ),
          ],
        ],
      ),
    );
  }
}
