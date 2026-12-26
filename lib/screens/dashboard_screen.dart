import 'package:flutter/material.dart';

import '../controllers/app_controller.dart';
import '../models/telemetry.dart';
import '../widgets/hydro_widgets.dart';

class DashboardScreen extends StatelessWidget {
  final AppController c;
  const DashboardScreen({super.key, required this.c});

  static const _dangerStates = {'SNS ERR', 'DOSE LIMIT', 'TDS LIMIT'};
  static const _warningStates = {'WARMUP', 'PAUSED R5', 'CAL HOLD'};

  Color? _stateColor(BuildContext context, String state) {
    if (_dangerStates.contains(state)) return danger(context);
    if (_warningStates.contains(state) || state.startsWith('TEST')) {
      return warning(context);
    }
    return null;
  }

  (String, Color) _operationMode(BuildContext context, Telemetry t) {
    final state = t.state;
    if (!c.online) return ('Offline', danger(context));
    if (state == 'CAL HOLD') return ('Kalibrasi', warning(context));
    if (state == 'PAUSED R5') return ('Dijeda', warning(context));
    if (state.startsWith('TEST')) return ('Uji Manual', warning(context));
    if (_dangerStates.contains(state)) return ('Proteksi', danger(context));
    if (!t.pump5) return ('DFT Jeda', infoBlue(context));
    return ('Otomatis', green(context));
  }

  String _ageLabel(int seconds) {
    if (seconds < 3) return 'Baru saja diperbarui';
    if (seconds < 60) return 'Diperbarui $seconds detik lalu';
    if (seconds < 3600) return 'Diperbarui ${seconds ~/ 60} menit lalu';
    return 'Diperbarui ${seconds ~/ 3600} jam lalu';
  }

  @override
  Widget build(BuildContext context) {
    final t = c.service.current;
    final showLiveValues = c.online;
    final waterOk = t.phOk && t.tdsOk;
    final sensorsOk = waterOk && t.dhtOk;
    final dhtOnlyFault = waterOk && !t.dhtOk;
    final stateColor = showLiveValues ? _stateColor(context, t.state) : null;
    final stateNeutral = !showLiveValues || t.state == 'Belum ada data';
    final (modeLabel, modeColor) = _operationMode(context, t);
    final ageSeconds = c.live ? c.telemetryAgeSeconds : null;
    final mixSeconds = showLiveValues ? t.mixSeconds : 0;
    return RefreshIndicator(
      onRefresh: () => c.syncNow(reconnect: true),
      child: ListView(
        key: const PageStorageKey('dashboard'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          if (!c.online) ...[
            InfoBanner(
              'ESP32 offline atau data telemetry lebih dari ${Telemetry.freshWindowMs ~/ 1000} detik.',
              icon: Icons.wifi_off_rounded,
              color: danger(context),
            ),
            if (ageSeconds != null) ...[
              const SizedBox(height: 6),
              Text(
                '${_ageLabel(ageSeconds)} · Tarik ke bawah untuk muat ulang',
                style: TextStyle(fontSize: 12, color: muted(context)),
              ),
            ],
            gap,
          ] else ...[
            InfoBanner(
              sensorsOk
                  ? 'Semua Sensor Normal'
                  : dhtOnlyFault
                  ? 'Sensor udara (DHT22) bermasalah · dosing pH/TDS tetap berjalan'
                  : 'Periksa sensor: data tidak valid',
              icon: sensorsOk
                  ? Icons.verified_user_rounded
                  : Icons.warning_rounded,
              success: sensorsOk,
              color: sensorsOk
                  ? null
                  : dhtOnlyFault
                  ? warning(context)
                  : danger(context),
            ),
            if (ageSeconds != null) ...[
              const SizedBox(height: 6),
              Text(
                '${_ageLabel(ageSeconds)} · Tarik ke bawah untuk muat ulang',
                style: TextStyle(fontSize: 12, color: muted(context)),
              ),
            ],
            gap,
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _Metric(
                  'pH Air',
                  showLiveValues ? (t.ph?.toStringAsFixed(2) ?? '--') : '--',
                  '',
                  'Target ${c.savedPh.toStringAsFixed(2)}',
                  ok: showLiveValues && t.phOk,
                  fault: showLiveValues && !t.phOk,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Metric(
                  'TDS',
                  showLiveValues ? (t.tds?.round().toString() ?? '--') : '--',
                  'ppm',
                  'Target ${c.savedTds.round()}',
                  ok: showLiveValues && t.tdsOk,
                  fault: showLiveValues && !t.tdsOk,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _Metric(
                  'Suhu',
                  showLiveValues ? (t.temp?.toStringAsFixed(1) ?? '--') : '--',
                  '°C',
                  null,
                  fault: showLiveValues && !t.dhtOk,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Metric(
                  'Kelembapan',
                  showLiveValues ? (t.hum?.toStringAsFixed(1) ?? '--') : '--',
                  '%',
                  null,
                  fault: showLiveValues && !t.dhtOk,
                ),
              ),
            ],
          ),
          gap,
          HydroCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CardHeading(
                  'Kontrol TinyML (MLP-MPC)',
                  icon: Icons.memory_rounded,
                  trailing: StatusBadge(
                    showLiveValues ? t.state : 'Tidak terhubung',
                    color: stateColor,
                    neutral: stateColor == null && stateNeutral,
                  ),
                ),
                gap,
                SoftBox(
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Cooldown Mixing',
                              style: TextStyle(
                                color: muted(context),
                                fontSize: 13,
                              ),
                            ),
                          ),
                          Text(
                            timerLabel(mixSeconds),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              fontFeatures: tabularFigures,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      LinearProgressIndicator(
                        value: (mixSeconds / 60).clamp(0.0, 1.0),
                        minHeight: 7,
                        backgroundColor: border(context),
                        color: green(context),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ],
                  ),
                ),
                gap,
                IntrinsicHeight(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Dosing terakhir',
                              style: TextStyle(
                                color: muted(context),
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              showLiveValues
                                  ? '${(t.lastDoseMs / 1000).toStringAsFixed(1)} detik'
                                  : '--',
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w600,
                                fontFeatures: tabularFigures,
                              ),
                            ),
                          ],
                        ),
                      ),
                      VerticalDivider(color: border(context), width: 28),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Mode Operasi',
                              style: TextStyle(
                                color: muted(context),
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              modeLabel,
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w600,
                                color: modeColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          gap,
          HydroCard(
            child: Column(
              children: [
                const CardHeading(
                  'Status Pompa & Aktuator',
                  icon: Icons.water_drop_rounded,
                ),
                gap,
                SoftBox(
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Pompa Sirkulasi (Relay 5)',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      StatusBadge(
                        showLiveValues
                            ? (c.pump ? 'AKTIF' : 'NONAKTIF')
                            : '--',
                        neutral: !showLiveValues || !c.pump,
                      ),
                    ],
                  ),
                ),
                gap,
                for (int row = 0; row < 2; row++)
                  Padding(
                    padding: EdgeInsets.only(top: row == 0 ? 0 : 10),
                    child: Row(
                      children: [
                        for (int col = 0; col < 2; col++) ...[
                          if (col == 1) const SizedBox(width: 10),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                border: Border.all(color: border(context)),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${AppController.pumpNames[row * 2 + col]} (R${row * 2 + col + 1})',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  StatusBadge(
                                    !showLiveValues
                                        ? '--'
                                        : (c.live
                                              ? t.raw['r${row * 2 + col + 1}'] ==
                                                    true
                                              : c.activeRelay ==
                                                    row * 2 + col + 1)
                                        ? 'Aktif'
                                        : 'Standby',
                                    neutral:
                                        !showLiveValues ||
                                        !(c.live
                                            ? t.raw['r${row * 2 + col + 1}'] ==
                                                  true
                                            : c.activeRelay ==
                                                  row * 2 + col + 1),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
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

class _Metric extends StatelessWidget {
  final String label, value, unit;
  final String? footer;
  final bool ok;
  final bool fault;
  const _Metric(
    this.label,
    this.value,
    this.unit,
    this.footer, {
    this.ok = false,
    this.fault = false,
  });
  @override
  Widget build(BuildContext context) {
    return HydroCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: muted(context),
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (fault)
                StatusBadge('Error', color: danger(context))
              else if (ok)
                const StatusBadge('OK'),
            ],
          ),
          const SizedBox(height: 14),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: value,
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.4,
                      fontFeatures: tabularFigures,
                    ),
                  ),
                  TextSpan(
                    text: unit.isEmpty ? '' : ' $unit',
                    style: TextStyle(fontSize: 15, color: muted(context)),
                  ),
                ],
              ),
            ),
          ),
          if (footer != null) ...[
            Divider(height: 22, color: subtle(context)),
            Text(
              footer!,
              style: TextStyle(fontSize: 12, color: muted(context)),
            ),
          ],
        ],
      ),
    );
  }
}
