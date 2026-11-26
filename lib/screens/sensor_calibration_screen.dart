import 'package:flutter/material.dart';

import '../controllers/app_controller.dart';
import '../widgets/hydro_widgets.dart';

class SensorCalibrationScreen extends StatelessWidget {
  final AppController c;
  final List<Widget> leading;
  const SensorCalibrationScreen({
    super.key,
    required this.c,
    this.leading = const [],
  });
  void update(VoidCallback change) {
    change();
    c.refresh();
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      ...leading,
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
                      fontSize: 11,
                      color: muted(context),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                StatusBadge(
                  c.live
                      ? (c.service.current.raw['ph_stable'] == true &&
                                c.service.current.raw['tds_stable'] == true
                            ? 'Stabil'
                            : 'Belum stabil')
                      : 'Stabil · Demo',
                  icon: Icons.check_circle_outline,
                ),
              ],
            ),
            gap,
            Row(
              children: [
                Expanded(
                  child: _Readout(
                    'Sinyal pH',
                    c.live
                        ? c.service.current.ph?.toStringAsFixed(2) ?? '--'
                        : '6.98',
                    'pH',
                    c.live
                        ? '${c.service.current.raw['v_ph'] ?? '--'} V'
                        : '2.512 V',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _Readout(
                    'Sinyal TDS',
                    c.live
                        ? c.service.current.tds?.toStringAsFixed(0) ?? '--'
                        : '705',
                    'ppm',
                    c.live
                        ? '${c.service.current.raw['v_tds'] ?? '--'} V'
                        : '1.420 V',
                  ),
                ),
              ],
            ),
            gap,
            const InfoBanner(
              'Pastikan elektroda dibilas dengan air akuades sebelum dicelupkan ke cairan buffer standar.',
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
              subtitle: 'Offset netral & kemiringan kurva sensor',
              icon: Icons.science_outlined,
            ),
            Divider(height: 28, color: border(context)),
            _buffer(
              context,
              1,
              'Buffer Netral (pH 7.00)',
              c.ph7Voltage,
              'Celupkan probe ke larutan buffer pH 7.00. Tunggu hingga voltase stabil.',
              'Simpan Kalibrasi pH 7',
              'CALPH7',
            ),
            Divider(height: 32, color: border(context)),
            _buffer(
              context,
              2,
              'Buffer Asam (pH 4.01)',
              c.ph4Voltage,
              'Bilas probe, lalu celupkan ke larutan buffer pH 4.01.',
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
            const CardHeading(
              'Kalibrasi TDS (1 Titik)',
              subtitle: 'Penyelarasan koefisien EC / K-Factor',
              icon: Icons.water_drop_outlined,
              color: Color(0xFF0284C7),
            ),
            Divider(height: 28, color: border(context)),
            Text(
              'Pilih Standar Solusi Kalibrasi',
              style: TextStyle(
                color: muted(context),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (final n in [500, 707, 1000]) ...[
                  if (n != 500) const SizedBox(width: 7),
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        backgroundColor: c.standard == n
                            ? green(context).withValues(alpha: .1)
                            : null,
                        side: BorderSide(
                          color: c.standard == n
                              ? green(context)
                              : border(context),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                        ),
                      ),
                      onPressed: () => update(() => c.standard = n.toDouble()),
                      child: Text(
                        '$n ppm',
                        style: TextStyle(
                          fontSize: 11,
                          color: c.standard == n
                              ? green(context)
                              : muted(context),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            gap,
            NumberControl(
              label: 'Nilai Larutan Standar (ppm)',
              value: c.standard,
              min: 100,
              max: 1000,
              step: 1,
              unit: 'ppm',
              onChanged: (v) => update(() => c.standard = v),
            ),
            gap,
            SoftBox(
              child: DetailRow(
                'Faktor K Sensor Aktif',
                Text(
                  c.tdsFactor.toStringAsFixed(3),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Larutan 1413 µS/cm ≈ 707 ppm pada skala 0,5.',
              style: TextStyle(fontSize: 10, color: muted(context)),
            ),
            gap,
            PrimaryAction(
              'Simpan Kalibrasi TDS',
              onPressed:
                  c.busy ||
                      !c.online ||
                      !c.canCalibrate ||
                      (c.live && c.service.current.raw['tds_stable'] != true)
                  ? null
                  : () => c.command('CALTDS:${c.standard.round()}'),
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
              icon: Icons.task_alt,
            ),
            gap,
            Text(
              c.status,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 8),
            Text(
              c.live
                  ? 'Tegangan dan faktor K dari ESP32.'
                  : 'Simulasi • Tegangan dan faktor K adalah data contoh.',
              style: TextStyle(fontSize: 10, color: muted(context)),
            ),
          ],
        ),
      ),
    ],
  );
  Widget _buffer(
    BuildContext context,
    int n,
    String title,
    double voltage,
    String instruction,
    String label,
    String command,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          CircleAvatar(
            radius: 11,
            backgroundColor: n == 1
                ? Theme.of(context).colorScheme.primary
                : muted(context),
            child: Text(
              '$n',
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      StatusBadge('Tersimpan: ${voltage.toStringAsFixed(3)} V', neutral: true),
      const SizedBox(height: 12),
      Text(
        instruction,
        style: TextStyle(color: muted(context), fontSize: 12, height: 1.6),
      ),
      gap,
      PrimaryAction(
        label,
        onPressed:
            c.busy ||
                !c.online ||
                !c.canCalibrate ||
                (c.live && c.service.current.raw['ph_stable'] != true)
            ? null
            : () => c.command(command),
      ),
    ],
  );
}

class _Readout extends StatelessWidget {
  final String label, value, unit, voltage;
  const _Readout(this.label, this.value, this.unit, this.voltage);
  @override
  Widget build(BuildContext context) => SoftBox(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: muted(context), fontSize: 12)),
        const SizedBox(height: 12),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: value,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1,
                ),
              ),
              TextSpan(
                text: ' $unit',
                style: TextStyle(fontSize: 11, color: muted(context)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Tegangan: $voltage',
          style: TextStyle(fontSize: 10, color: muted(context)),
        ),
      ],
    ),
  );
}
