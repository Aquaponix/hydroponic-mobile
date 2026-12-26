import 'package:flutter/material.dart';

import '../controllers/app_controller.dart';
import '../widgets/hydro_widgets.dart';

class SensorCalibrationScreen extends StatefulWidget {
  final AppController c;
  final List<Widget> leading;
  const SensorCalibrationScreen({
    super.key,
    required this.c,
    this.leading = const [],
  });
  @override
  State<SensorCalibrationScreen> createState() =>
      _SensorCalibrationScreenState();
}

class _SensorCalibrationScreenState extends State<SensorCalibrationScreen> {
  static const _tdsPresetRows = [
    [342, 500, 707],
    [1000, 1382, 1500],
  ];

  final formKey = GlobalKey<FormState>();
  AppController get c => widget.c;

  void update(VoidCallback change) {
    change();
    c.refresh();
  }

  String _formatRawVoltage(Object? value) =>
      value is num && value.isFinite ? '${value.toStringAsFixed(3)} V' : '-- V';

  @override
  Widget build(BuildContext context) {
    final phStable =
        !c.live || (c.online && c.service.current.raw['ph_stable'] == true);
    final tdsStable =
        !c.live || (c.online && c.service.current.raw['tds_stable'] == true);
    final anyStable = phStable || tdsStable;
    final allStable = phStable && tdsStable;
    final badgeText = !c.live
        ? 'Stabil · Demo'
        : !c.online
        ? 'ESP32 Offline'
        : allStable
        ? 'pH & TDS stabil'
        : phStable
        ? 'pH stabil'
        : tdsStable
        ? 'TDS stabil'
        : 'Belum stabil';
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
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'TELEMETRI MENTAH',
                        style: TextStyle(
                          fontSize: 12,
                          color: muted(context),
                          fontWeight: FontWeight.w600,
                          letterSpacing: .4,
                        ),
                      ),
                    ),
                    StatusBadge(
                      badgeText,
                      color: c.live && !c.online
                          ? danger(context)
                          : anyStable
                          ? null
                          : warning(context),
                      icon: c.live && !c.online
                          ? Icons.wifi_off_rounded
                          : anyStable
                          ? Icons.check_circle_rounded
                          : Icons.hourglass_bottom_rounded,
                    ),
                  ],
                ),
                gap,
                Row(
                  children: [
                    Expanded(
                      child: _Readout(
                        'Sinyal pH',
                        !c.live
                            ? '6.98'
                            : c.online
                            ? c.service.current.ph?.toStringAsFixed(2) ?? '--'
                            : '--',
                        'pH',
                        !c.live
                            ? '2.512 V'
                            : c.online
                            ? _formatRawVoltage(c.service.current.raw['v_ph'])
                            : '-- V',
                        stable: phStable,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _Readout(
                        'Sinyal TDS',
                        !c.live
                            ? '705'
                            : c.online
                            ? c.service.current.tds?.toStringAsFixed(0) ?? '--'
                            : '--',
                        'ppm',
                        !c.live
                            ? '1.420 V'
                            : c.online
                            ? _formatRawVoltage(c.service.current.raw['v_tds'])
                            : '-- V',
                        stable: tdsStable,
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
                  'Kalibrasi pH (2 Titik)',
                  icon: Icons.science_rounded,
                ),
                Divider(height: 26, color: border(context)),
                _buffer(
                  context,
                  1,
                  'Buffer Netral (pH 7.00)',
                  c.displayPh7Voltage,
                  'Celupkan probe di buffer pH 7.00 hingga stabil.',
                  'Simpan Kalibrasi pH 7',
                  'CALPH7',
                ),
                Divider(height: 30, color: border(context)),
                _buffer(
                  context,
                  2,
                  'Buffer Asam (pH 4.00)',
                  c.displayPh4Voltage,
                  'Bilas probe, lalu celupkan di buffer pH 4.00.',
                  'Simpan Kalibrasi pH 4',
                  'CALPH4',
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
                  'Kalibrasi TDS (1 Titik)',
                  icon: Icons.water_drop_rounded,
                  color: infoBlue(context),
                ),
                Divider(height: 26, color: border(context)),
                for (var rowIdx = 0; rowIdx < _tdsPresetRows.length; rowIdx++) ...[
                  if (rowIdx > 0) const SizedBox(height: 8),
                  Row(
                    children: [
                      for (var i = 0; i < _tdsPresetRows[rowIdx].length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: _tdsPresetButton(
                            context,
                            _tdsPresetRows[rowIdx][i],
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                Text(
                  'Pilihan cairan standar umum: 342 (NaCl), 500, 707 (EC 1413 µS/cm), 1000, 1382, dan 1500 ppm — atau masukkan nilai lain (100–2500 ppm).',
                  style: TextStyle(
                    fontSize: 12,
                    color: muted(context),
                    height: 1.45,
                  ),
                ),
                gap,
                NumberControl(
                  label: 'Nilai Larutan Standar (ppm)',
                  value: c.standard,
                  min: 100,
                  max: 2500,
                  step: 1,
                  unit: 'ppm',
                  onChanged: (v) => update(() => c.standard = v),
                ),
                gap,
                SoftBox(
                  child: DetailRow(
                    'Faktor K Sensor Aktif',
                    Text(
                      c.displayTdsFactor?.toStringAsFixed(3) ?? '--',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontFeatures: tabularFigures,
                      ),
                    ),
                  ),
                ),
                gap,
                PrimaryAction(
                  'Simpan Kalibrasi TDS',
                  loading: c.busy,
                  onPressed:
                      c.busy ||
                          !c.online ||
                          !c.canCalibrate ||
                          (c.live &&
                              c.service.current.raw['tds_stable'] != true)
                      ? null
                      : () async {
                          if (formKey.currentState!.validate()) {
                            FocusScope.of(context).unfocus();
                            await c.command('CALTDS:${c.standard.round()}');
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
                  'Status Kalibrasi Terakhir',
                  icon: Icons.task_alt_rounded,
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

  Widget _buffer(
    BuildContext context,
    int n,
    String title,
    double? voltage,
    String instruction,
    String label,
    String command,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          CircleAvatar(
            radius: 12,
            backgroundColor: n == 1
                ? Theme.of(context).colorScheme.primary
                : muted(context),
            child: Text(
              '$n',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      StatusBadge(
        voltage == null
            ? 'Tersimpan: --'
            : 'Tersimpan: ${voltage.toStringAsFixed(3)} V',
        neutral: true,
      ),
      const SizedBox(height: 12),
      Text(
        instruction,
        style: TextStyle(color: muted(context), fontSize: 13, height: 1.5),
      ),
      gap,
      PrimaryAction(
        label,
        tonal: true,
        loading: c.busy,
        onPressed:
            c.busy ||
                !c.online ||
                !c.canCalibrate ||
                (c.live && c.service.current.raw['ph_stable'] != true)
            ? null
            : () async {
                await c.command(command);
                if (context.mounted) {
                  showActionSnackBar(
                    context,
                    c.status,
                    isError: !c.lastCommandSucceeded,
                  );
                }
              },
      ),
    ],
  );
  Widget _tdsPresetButton(BuildContext context, int n) {
    final selected = c.standard.round() == n;
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        backgroundColor: selected
            ? green(context).withValues(alpha: .1)
            : null,
        side: BorderSide(
          color: selected ? green(context) : border(context),
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(11),
        ),
      ),
      onPressed: () => update(() => c.standard = n.toDouble()),
      child: Text(
        '$n ppm',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 12.5,
          fontFeatures: tabularFigures,
          color: selected ? green(context) : muted(context),
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _Readout extends StatelessWidget {
  final String label, value, unit, voltage;
  final bool stable;
  const _Readout(
    this.label,
    this.value,
    this.unit,
    this.voltage, {
    required this.stable,
  });
  @override
  Widget build(BuildContext context) => SoftBox(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: muted(context),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Icon(
              stable
                  ? Icons.check_circle_rounded
                  : Icons.hourglass_bottom_rounded,
              size: 14,
              color: stable ? green(context) : warning(context),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: value,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.4,
                  fontFeatures: tabularFigures,
                ),
              ),
              TextSpan(
                text: ' $unit',
                style: TextStyle(fontSize: 12.5, color: muted(context)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Tegangan: $voltage',
          style: TextStyle(
            fontSize: 12,
            color: muted(context),
            fontFeatures: tabularFigures,
          ),
        ),
      ],
    ),
  );
}
