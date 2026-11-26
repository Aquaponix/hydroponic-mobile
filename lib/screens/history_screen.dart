import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../controllers/app_controller.dart';
import '../widgets/hydro_widgets.dart';
import '../widgets/trend_chart.dart';

class HistoryScreen extends StatefulWidget {
  final AppController c;
  const HistoryScreen({super.key, required this.c});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  int range = 0;
  List<double> samples(List<double> base) => [
    for (int i = 0; i < base.length; i++) base[(i + range) % base.length],
  ];
  double average(List<double> data) =>
      data.reduce((a, b) => a + b) / data.length;
  @override
  Widget build(BuildContext context) {
    final ph = samples([5.96, 6.08, 5.94, 6.28, 6.12, 6.04, 6.1, 6.02]);
    final tds = samples([990.0, 970, 930, 865, 975, 1002, 1000, 985]);
    final temp = samples([24.1, 24.4, 26.2, 28.5, 27.4, 26.6, 26.7, 26.4]);
    final hum = samples([69.0, 71, 68, 63, 65, 69, 68, 68.5]);
    final times = [
      ['00:00', '06:00', '12:00', '18:00', 'Skrg'],
      ['H-7', 'H-5', 'H-3', 'H-1', 'Skrg'],
      ['H-30', 'H-22', 'H-15', 'H-7', 'Skrg'],
    ][range];
    return ListView(
      key: const PageStorageKey('history'),
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Segments(
                labels: const ['24 Jam', '7 Hari', '30 Hari'],
                selected: range,
                onChanged: (v) => setState(() => range = v),
              ),
            ),
            const SizedBox(width: 10),
            IconButton.outlined(
              tooltip: 'Ekspor data contoh',
              onPressed: () => _export(context, ph, tds, temp, hum),
              icon: const Icon(Icons.file_download_outlined, size: 20),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          '↻ Data contoh • ESP32 Node-01',
          style: TextStyle(color: muted(context), fontSize: 11),
        ),
        gap,
        _chart(
          context,
          'Tren pH Air',
          green(context),
          '${average(ph).toStringAsFixed(2)} pH',
          const StatusBadge('Stabil'),
          TrendChart(
            values: ph,
            min: 5.5,
            max: 7,
            color: green(context),
            times: times,
            ph: true,
          ),
          'Target Ideal: 5.65–6.35 pH',
          'Rentang: ${ph.reduce(math.min).toStringAsFixed(2)}–${ph.reduce(math.max).toStringAsFixed(2)}',
        ),
        gap,
        _chart(
          context,
          'Tren TDS Nutrisi',
          const Color(0xFF036A96),
          '${average(tds).round()} ppm',
          StatusBadge('Target ${widget.c.savedTds.round()}', neutral: true),
          TrendChart(
            values: tds,
            min: 700,
            max: math.max(1150, widget.c.savedTds + 100),
            color: const Color(0xFF036A96),
            times: times,
            target: widget.c.savedTds,
          ),
          'Garis putus-putus: target',
          'Data nutrisi simulasi',
        ),
        gap,
        HydroCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CardHeading(
                'Suhu & Kelembapan',
                subtitle: 'Sensor Ruang: DHT22',
                icon: Icons.device_thermostat,
                color: Color(0xFFD97706),
              ),
              const SizedBox(height: 12),
              const Wrap(
                spacing: 8,
                children: [
                  StatusBadge('26.4°C', color: Color(0xFFD97706)),
                  StatusBadge('68.5%', color: Color(0xFF0284C7)),
                ],
              ),
              gap,
              TrendChart(
                values: temp,
                secondary: hum,
                min: 22,
                max: 31,
                color: const Color(0xFFD97706),
                times: times,
              ),
              Divider(height: 24, color: border(context)),
              Text(
                'Suhu: sumbu kiri (°C) • Kelembapan: kanan (%)',
                style: TextStyle(fontSize: 10, color: muted(context)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const Text(
          'Log Aktivitas & Peristiwa',
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w700,
            letterSpacing: -.5,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          'Contoh riwayat dan aktivitas sesi simulasi',
          style: TextStyle(color: muted(context), fontSize: 11),
        ),
        gap,
        for (final log in widget.c.logs) ...[
          _log(
            context,
            Icons.task_alt,
            log,
            'Perintah pada sesi simulasi',
            'Baru',
            'Simulasi',
          ),
          const SizedBox(height: 10),
        ],
        _log(
          context,
          Icons.water_drop_outlined,
          'Dosing Nutrisi AB Selesai',
          'Pompa R3 & R4 aktif 1.2 dtk (TDS 875 → 990 ppm)',
          '14:32',
          'Relay 3 & 4',
        ),
        gap,
        _log(
          context,
          Icons.science_outlined,
          'Kalibrasi Sensor pH 7.0',
          'Offset tersimpan 2.512 V via Kalibrasi',
          '12:15',
          'Kalibrasi',
        ),
        gap,
        _log(
          context,
          Icons.science_outlined,
          'Dosing pH Down Selesai',
          'Pompa R2 aktif 0.8 dtk (pH 6.42 → 6.02)',
          '09:40',
          'Relay 2',
        ),
        gap,
        _log(
          context,
          Icons.sync,
          'Pompa Sirkulasi Dinyalakan',
          'Contoh perintah manual Relay 5',
          '06:00',
          'Info',
        ),
      ],
    );
  }

  Widget _chart(
    BuildContext context,
    String title,
    Color color,
    String avg,
    Widget badge,
    Widget chart,
    String left,
    String right,
  ) => HydroCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.circle, size: 10, color: color),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -.5,
                ),
              ),
            ),
            badge,
          ],
        ),
        const SizedBox(height: 10),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'Rata-rata: ',
                style: TextStyle(color: muted(context), fontSize: 12),
              ),
              TextSpan(
                text: avg,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        chart,
        Divider(height: 24, color: border(context)),
        Wrap(
          spacing: 10,
          runSpacing: 6,
          children: [
            Text(
              left,
              style: TextStyle(
                fontSize: 10,
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(right, style: TextStyle(fontSize: 10, color: muted(context))),
          ],
        ),
      ],
    ),
  );
  Widget _log(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    String time,
    String tag,
  ) => HydroCard(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconTile(icon),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    time,
                    style: TextStyle(fontSize: 10, color: muted(context)),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 11,
                  color: muted(context),
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const StatusBadge('Demo'),
                  const Spacer(),
                  Text(
                    tag,
                    style: TextStyle(fontSize: 10, color: muted(context)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
  Future<void> _export(
    BuildContext context,
    List<double> ph,
    List<double> tds,
    List<double> temp,
    List<double> hum,
  ) async {
    final csv =
        'sample,ph,tds,temp,hum\n${List.generate(ph.length, (i) => '$i,${ph[i]},${tds[i]},${temp[i]},${hum[i]}').join('\n')}';
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ekspor data contoh'),
        content: SingleChildScrollView(
          child: SelectableText(csv, style: const TextStyle(fontSize: 11)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: csv));
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Salin CSV'),
          ),
        ],
      ),
    );
  }
}
