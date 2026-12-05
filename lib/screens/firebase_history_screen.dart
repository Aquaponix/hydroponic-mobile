import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/telemetry.dart';
import '../services/firebase_telemetry_service.dart';
import '../widgets/hydro_widgets.dart';
import '../widgets/trend_chart.dart';

class FirebaseHistoryScreen extends StatefulWidget {
  final FirebaseTelemetryService? service;
  final Future<List<Map<String, dynamic>>> Function(Duration range)? loader;
  final Telemetry? currentTelemetry;
  const FirebaseHistoryScreen({
    super.key,
    this.service,
    this.loader,
    this.currentTelemetry,
  }) : assert(service != null || loader != null);

  static String formatTimestamp(Object? ts) {
    if (ts is! num) return '-';
    return DateTime.fromMillisecondsSinceEpoch(ts.toInt())
        .toLocal()
        .toString()
        .split('.')
        .first;
  }

  static String sanitizeCsvCell(Object? value) {
    var text = (value ?? '').toString();
    if (text.isNotEmpty &&
        const {'=', '+', '-', '@', '\t', '\r'}.contains(text[0])) {
      text = "'$text";
    }
    return '"${text.replaceAll('"', '""')}"';
  }

  static String buildCsv(List<Map<String, dynamic>> rows) {
    const header = [
      'ts',
      'time_local',
      'type',
      'message',
      'event_id',
      'ph',
      'tds',
      'temp',
      'hum',
    ];
    final lines = <String>[header.join(',')];
    for (final r in rows) {
      final ts = r['ts'];
      final values = <Object?>[
        ts,
        ts is num ? formatTimestamp(ts) : '',
        r['type'],
        r['message'],
        r['event_id'],
        r['ph_ok'] == true ? r['ph'] : '',
        r['tds_ok'] == true ? r['tds'] : '',
        r['dht_ok'] == true ? r['temp'] : '',
        r['dht_ok'] == true ? r['hum'] : '',
      ];
      lines.add(values.map(sanitizeCsvCell).join(','));
    }
    return lines.join('\n');
  }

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

  @override
  void didUpdateWidget(covariant FirebaseHistoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.service != widget.service ||
        oldWidget.loader != widget.loader) {
      reload();
    }
  }

  void reload() {
    final duration = Duration(days: days[range]);
    data = widget.loader != null
        ? widget.loader!(duration)
        : widget.service!.history(duration);
  }

  (double, double) _bounds(
    List<double?> values,
    double defaultMin,
    double defaultMax,
    double floor,
    double ceiling,
  ) {
    var low = defaultMin;
    var high = defaultMax;
    for (final v in values) {
      if (v == null || !v.isFinite) continue;
      if (v < low) low = math.max(floor, v - (defaultMax - defaultMin) * 0.1);
      if (v > high) {
        high = math.min(ceiling, v + (defaultMax - defaultMin) * 0.1);
      }
    }
    return (low, math.max(high, low + 1));
  }

  @override
  Widget build(BuildContext context) {
    final telemetry = widget.currentTelemetry ?? widget.service?.current;
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: data,
      builder: (context, snapshot) {
        final rows = (snapshot.data ?? const <Map<String, dynamic>>[])
            .where((row) => row['ts'] is num)
            .toList();
        final samples = rows
            .where((row) => row['type'] == 'telemetry')
            .toList();
        final events = rows.reversed
            .where((row) => row['type'] != 'telemetry')
            .toList();
        final timestamps = [
          for (final r in samples) (r['ts'] as num).toInt(),
        ];
        final timeLabels = samples.isEmpty
            ? const <String>[]
            : [
                FirebaseHistoryScreen.formatTimestamp(samples.first['ts']),
                if (samples.length > 1)
                  FirebaseHistoryScreen.formatTimestamp(samples.last['ts']),
              ];
        final metrics = [
          (
            key: 'ph',
            title: 'pH Air',
            unit: 'pH',
            decimals: 2,
            okKey: 'ph_ok',
            defMin: 4.5,
            defMax: 7.5,
            floor: 0.0,
            ceil: 14.0,
            color: green(context),
            isPh: true,
            target: telemetry?.spPh,
            semantics: 'Grafik riwayat pH air',
          ),
          (
            key: 'tds',
            title: 'TDS (ppm)',
            unit: 'ppm',
            decimals: 0,
            okKey: 'tds_ok',
            defMin: 0.0,
            defMax: math.max(2000.0, (telemetry?.spTds ?? 1000) + 300),
            floor: 0.0,
            ceil: 5000.0,
            color: infoBlue(context),
            isPh: false,
            target: telemetry?.spTds,
            semantics: 'Grafik riwayat TDS nutrisi',
          ),
          (
            key: 'temp',
            title: 'Suhu udara (°C)',
            unit: '°C',
            decimals: 1,
            okKey: 'dht_ok',
            defMin: 15.0,
            defMax: 40.0,
            floor: -40.0,
            ceil: 80.0,
            color: warning(context),
            isPh: false,
            target: null,
            semantics: 'Grafik riwayat suhu udara',
          ),
          (
            key: 'hum',
            title: 'Kelembapan (%)',
            unit: '%',
            decimals: 1,
            okKey: 'dht_ok',
            defMin: 0.0,
            defMax: 100.0,
            floor: 0.0,
            ceil: 100.0,
            color: infoBlue(context),
            isPh: false,
            target: null,
            semantics: 'Grafik riwayat kelembapan udara',
          ),
        ];

        return RefreshIndicator(
          onRefresh: () async {
            setState(reload);
            try {
              await data;
            } catch (_) {
              // Handled cleanly by FutureBuilder.
            }
          },
          child: CustomScrollView(
            key: const PageStorageKey('firebase-history'),
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              sliver: SliverList.list(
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
                        icon: const Icon(Icons.refresh_rounded),
                      ),
                      IconButton(
                        tooltip: 'Salin CSV',
                        onPressed: rows.isEmpty
                            ? null
                            : () async {
                                final csv = FirebaseHistoryScreen.buildCsv(
                                  rows,
                                );
                                await Clipboard.setData(
                                  ClipboardData(text: csv),
                                );
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('CSV riwayat disalin'),
                                    ),
                                  );
                                }
                              },
                        icon: const Icon(Icons.download_rounded),
                      ),
                    ],
                  ),
                  gap,
                  if (snapshot.connectionState == ConnectionState.waiting) ...[
                    const LinearProgressIndicator(),
                    gap,
                  ],
                  if (snapshot.hasError) ...[
                    InfoBanner(
                      'Riwayat gagal dimuat: ${snapshot.error}',
                      icon: Icons.error_rounded,
                      color: danger(context),
                    ),
                    gap,
                  ],
                  if (rows.length >= FirebaseTelemetryService.maxHistoryRows) ...[
                    InfoBanner(
                      'Menampilkan maksimal ${FirebaseTelemetryService.maxHistoryRows} catatan pertama pada rentang ini.',
                      icon: Icons.info_rounded,
                      color: warning(context),
                    ),
                    gap,
                  ],
                  if (!snapshot.hasError &&
                      snapshot.connectionState == ConnectionState.done &&
                      rows.isEmpty) ...[
                    const InfoBanner(
                      'Belum ada riwayat ESP32 pada rentang ini.',
                    ),
                    gap,
                  ],
                  if (samples.isNotEmpty)
                    for (final metric in metrics) ...[
                      Builder(
                        builder: (context) {
                          final values = [
                            for (final r in samples)
                              r[metric.okKey] == true
                                  ? (r[metric.key] as num?)?.toDouble()
                                  : null,
                          ];
                          final (minY, maxY) = _bounds(
                            values,
                            metric.defMin,
                            metric.defMax,
                            metric.floor,
                            metric.ceil,
                          );
                          final valid = values.whereType<double>().toList();
                          final summary = valid.isEmpty
                              ? null
                              : 'Rata-rata ${(valid.reduce((a, b) => a + b) / valid.length).toStringAsFixed(metric.decimals)} ${metric.unit} • Rentang ${valid.reduce(math.min).toStringAsFixed(metric.decimals)}–${valid.reduce(math.max).toStringAsFixed(metric.decimals)}';
                          return HydroCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CardHeading(
                                  metric.title,
                                  subtitle: summary,
                                  trailing: metric.target != null
                                      ? StatusBadge(
                                          'Target ${metric.target!.toStringAsFixed(metric.decimals)}',
                                          neutral: true,
                                        )
                                      : null,
                                ),
                                gap,
                                TrendChart(
                                  values: values,
                                  timestamps: timestamps,
                                  min: minY,
                                  max: maxY,
                                  color: metric.color,
                                  times: timeLabels,
                                  ph: metric.isPh,
                                  target: metric.target,
                                  semanticsLabel: metric.semantics,
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      gap,
                    ],
                  const CardHeading('Log Aktivitas & Peristiwa'),
                  gap,
                  if (!snapshot.hasError &&
                      snapshot.connectionState == ConnectionState.done &&
                      events.isEmpty) ...[
                    const InfoBanner(
                      'Belum ada catatan aktivitas atau peristiwa pada rentang ini.',
                    ),
                    gap,
                  ],
                ],
              ),
            ),
            if (events.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                sliver: SliverList.separated(
                  itemCount: events.length,
                  separatorBuilder: (_, _) => gap,
                  itemBuilder: (context, index) {
                    final row = events[index];
                    return HydroCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            row['message'] as String? ??
                                row['type']?.toString() ??
                                'Peristiwa',
                          ),
                          Text(
                            FirebaseHistoryScreen.formatTimestamp(row['ts']),
                            style: TextStyle(
                              color: muted(context),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
        );
      },
    );
  }
}
