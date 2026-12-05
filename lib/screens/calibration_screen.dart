import 'package:flutter/material.dart';

import '../controllers/app_controller.dart';
import '../widgets/hydro_widgets.dart';
import 'sensor_calibration_screen.dart';
import 'pump_calibration_screen.dart';

class CalibrationScreen extends StatefulWidget {
  final AppController c;
  const CalibrationScreen({super.key, required this.c});
  @override
  State<CalibrationScreen> createState() => _CalibrationScreenState();
}

class _CalibrationScreenState extends State<CalibrationScreen> {
  int tab = 0;
  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final leading = <Widget>[
      Segments(
        labels: const ['Sensor (pH & TDS)', 'Pompa (Dosing)'],
        icons: const [Icons.sensors_rounded, Icons.water_drop_rounded],
        selected: tab,
        onChanged: (v) => setState(() => tab = v),
      ),
      gap,
      if (c.live && !c.calibrationReady) ...[
        InfoBanner(
          c.online
              ? 'Biarkan probe di tandon. Hentikan sirkulasi dan tunggu konfirmasi ESP32 sebelum memindahkan probe atau selang.'
              : 'Kalibrasi dapat dilihat. Hubungkan ESP32 lalu hentikan sirkulasi sebelum memindahkan probe atau menjalankan kalibrasi.',
        ),
        gap,
        PrimaryAction(
          'Hentikan sirkulasi untuk kalibrasi',
          onPressed: c.busy || !c.online ? null : c.prepareCalibration,
        ),
        gap,
      ],
      if (c.live && c.calibrationReady) ...[
        PrimaryAction(
          'Probe & selang sudah kembali; aktifkan sirkulasi',
          onPressed: c.busy || !c.online ? null : () => c.setPump(true),
        ),
        gap,
      ],
    ];
    return tab == 0
        ? SensorCalibrationScreen(c: c, leading: leading)
        : PumpCalibrationScreen(c: c, leading: leading);
  }
}
