import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/firebase_telemetry_service.dart';
import '../widgets/hydro_widgets.dart';
import '../widgets/trend_chart.dart';

class FirebaseHistoryScreen extends StatefulWidget {
  final FirebaseTelemetryService service;
  const FirebaseHistoryScreen({super.key, required this.service});
  @override
  State<FirebaseHistoryScreen> createState() => _FirebaseHistoryScreenState();
}

class _FirebaseHistoryScreenState extends State<FirebaseHistoryScreen> {
  int range = 0;
  late Future<List<Map<String, dynamic>>> data;
  static const days = [1, 7, 30];
  @override
  void initState() {
    super.initState();
    reload();
  }

  void reload() {
    data = widget.service.history(Duration(days: days[range]));
  }

  String time(num ts) =>
      DateTime.fromMillisecondsSinceEpoch(ts.toInt())
          .toLocal()
          .toString()
          .split('.')
          .first;
  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<Map<String, dynamic>>>(
    future: data,
    builder: (context, snapshot) {
      final rows = snapshot.data ?? [];
      final samples = rows.where((row) => row['type'] == 'telemetry').toList();
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Segments(
            labels: const ['24 Jam', '7 Hari', '30 Hari'],
            selected: range,
            onChanged: (value) => setState(() {
              range = value;
              reload();
            }),
          ),
          gap,
          Row(
            children: [
              Expanded(
                child: Text(
                  '${rows.length} catatan • waktu lokal',
                  style: TextStyle(color: muted(context)),
                ),
              ),
              IconButton(
                tooltip: 'Muat ulang',
                onPressed: () => setState(reload),
                icon: const Icon(Icons.refresh),
              ),
              IconButton(
                tooltip: 'Salin CSV',
                onPressed: rows.isEmpty
                    ? null
                    : () async {
                        String cell(Object? value) =>
                            '"${(value ?? '').toString().replaceAll('"', '""')}"';
                        const fields = [
                          'ts',
                          'type',
                          'message',
                          'event_id',
                          'ph',
                          'tds',
                          'temp',
                          'hum',
                        ];
                        final csv = [
                          fields.join(','),
                          ...rows.map(
                            (r) => fields.map((f) => cell(r[f])).join(','),
                          ),
                        ].join('\n');
                        await Clipboard.setData(ClipboardData(text: csv));
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('CSV riwayat disalin'),
                            ),
                          );
                        }
                      },
                icon: const Icon(Icons.file_download_outlined),
              ),
            ],
          ),
          gap,
          if (snapshot.connectionState == ConnectionState.waiting)
            const LinearProgressIndicator(),
          if (snapshot.hasError)
            InfoBanner('Riwayat gagal dimuat: ${snapshot.error}'),
          if (!snapshot.hasError &&
              snapshot.connectionState == ConnectionState.done &&
              rows.isEmpty)
            const InfoBanner('Belum ada riwayat ESP32 pada rentang ini.'),
          for (final metric in [
            ('ph', 'pH Air', 0.0, 14.0, 'ph_ok'),
            ('tds', 'TDS (ppm)', 0.0, 2500.0, 'tds_ok'),
            ('temp', 'Suhu udara (°C)', -10.0, 60.0, 'dht_ok'),
            ('hum', 'Kelembapan (%)', 0.0, 100.0, 'dht_ok'),
          ]) ...[
            if (samples.isNotEmpty)
              HydroCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CardHeading(metric.$2),
                    gap,
                    TrendChart(
                      values: [
                        for (final r in samples)
                          r[metric.$5] == true
                              ? (r[metric.$1] as num?)?.toDouble()
                              : null,
                      ],
                      timestamps: [
                        for (final r in samples) (r['ts'] as num).toInt(),
                      ],
                      min: metric.$3,
                      max: metric.$4,
                      color: green(context),
                      times: [
                        time(samples.first['ts'] as num),
                        if (samples.length > 1) time(samples.last['ts'] as num),
                      ],
                    ),
                  ],
                ),
              ),
            gap,
          ],
          const CardHeading('Log Aktivitas & Peristiwa'),
          gap,
          for (final row in rows.reversed.where(
            (r) => r['type'] != 'telemetry',
          )) ...[
            HydroCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(row['message'] as String? ?? row['type'].toString()),
                  Text(
                    time(row['ts'] as num),
                    style: TextStyle(color: muted(context), fontSize: 12),
                  ),
                ],
              ),
            ),
            gap,
          ],
        ],
      );
    },
  );
}
