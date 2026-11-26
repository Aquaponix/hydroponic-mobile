import 'package:flutter/material.dart';

import '../controllers/app_controller.dart';
import '../widgets/hydro_widgets.dart';

class DashboardScreen extends StatelessWidget {
  final AppController c;
  const DashboardScreen({super.key, required this.c});
  @override
  Widget build(BuildContext context) {
    final t = c.service.current;
    return ListView(
      key: const PageStorageKey('dashboard'),
      padding: const EdgeInsets.all(16),
      children: [
        if (c.online) ...[
          InfoBanner(
            t.phOk && t.tdsOk && t.dhtOk
                ? 'Semua Sensor Normal'
                : 'Periksa sensor: data tidak valid',
            success: t.phOk && t.tdsOk && t.dhtOk,
          ),
          gap,
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _Metric(
                'pH Air',
                t.ph?.toStringAsFixed(2) ?? '--',
                '',
                'Target ${c.savedPh.toStringAsFixed(2)}',
                badge: c.live ? (c.online ? 'Terukur' : 'Data lama') : 'Ideal',
                ok: c.online,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _Metric(
                'TDS',
                t.tds?.round().toString() ?? '--',
                'ppm',
                'Target ${c.savedTds.round()}',
                badge: c.live ? (c.online ? 'Terukur' : 'Data lama') : 'Ideal',
                ok: c.online,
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
                t.temp?.toStringAsFixed(1) ?? '--',
                '°C',
                'Kondisi',
                badge: c.live ? (c.online ? 'Terukur' : 'Data lama') : 'Normal',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _Metric(
                'Kelembapan',
                t.hum?.toStringAsFixed(1) ?? '--',
                '%',
                'Kondisi',
                badge: c.live ? (c.online ? 'Terukur' : 'Data lama') : 'Normal',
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
                'Status Fuzzy Sugeno',
                icon: Icons.memory,
                trailing: StatusBadge(t.state),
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
                              fontSize: 12,
                            ),
                          ),
                        ),
                        Text(
                          timerLabel(t.mixSeconds),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    LinearProgressIndicator(
                      value: t.mixSeconds / 60,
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
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            '${(t.lastDoseMs / 1000).toStringAsFixed(1)} dtk',
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w600,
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
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            'Otomatis',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w600,
                              color: green(context),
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
                icon: Icons.water_drop_outlined,
                trailing: StatusBadge('5 Relay', neutral: true),
              ),
              gap,
              SoftBox(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Pompa Sirkulasi (Relay 5)',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            'Sirkulasi Utama',
                            style: TextStyle(
                              color: muted(context),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    StatusBadge(
                      c.pump ? 'AKTIF' : 'NONAKTIF',
                      neutral: !c.pump,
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
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              border: Border.all(color: border(context)),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${AppController.pumpNames[row * 2 + col]} (R${row * 2 + col + 1})',
                                  style: const TextStyle(fontSize: 11),
                                ),
                                const SizedBox(height: 7),
                                StatusBadge(
                                  (c.live
                                          ? t.raw['r${row * 2 + col + 1}'] ==
                                                true
                                          : c.activeRelay == row * 2 + col + 1)
                                      ? 'Aktif'
                                      : 'Standby',
                                  neutral: !(c.live
                                      ? t.raw['r${row * 2 + col + 1}'] == true
                                      : c.activeRelay == row * 2 + col + 1),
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
        const SizedBox(height: 12),
        Text(
          c.live
              ? (c.online
                    ? 'Data langsung dari ESP32'
                    : 'Data terakhir • ESP32 belum terhubung')
              : 'Data simulasi • Belum terhubung ke perangkat',
          textAlign: TextAlign.center,
          style: TextStyle(color: muted(context), fontSize: 10),
        ),
      ],
    );
  }
}

class _Metric extends StatelessWidget {
  final String label, value, unit, footer, badge;
  final bool ok;
  const _Metric(
    this.label,
    this.value,
    this.unit,
    this.footer, {
    required this.badge,
    this.ok = false,
  });
  @override
  Widget build(BuildContext context) => HydroCard(
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(color: muted(context), fontSize: 13),
              ),
            ),
            if (ok) const StatusBadge('OK'),
          ],
        ),
        const SizedBox(height: 16),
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
                    letterSpacing: -1,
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
        Divider(height: 25, color: subtle(context)),
        Wrap(
          spacing: 5,
          runSpacing: 5,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(footer, style: TextStyle(fontSize: 11, color: muted(context))),
            StatusBadge(badge),
          ],
        ),
      ],
    ),
  );
}
