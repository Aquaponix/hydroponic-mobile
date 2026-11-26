import 'package:flutter/material.dart';

import '../controllers/app_controller.dart';
import '../widgets/hydro_widgets.dart';

class PumpCalibrationScreen extends StatelessWidget {
  final AppController c;
  final List<Widget> leading;
  const PumpCalibrationScreen({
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
      const InfoBanner(
        'Siapkan gelas ukur, nyalakan pompa 10 detik, lalu masukkan volume air (mL) yang keluar agar takaran pH & Nutrisi A/B seimbang.',
        icon: Icons.science_outlined,
      ),
      gap,
      HydroCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'PILIH POMPA & UJI 10 DETIK',
              style: TextStyle(
                color: muted(context),
                fontSize: 12,
                fontWeight: FontWeight.w600,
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
                    'Faktor Saat Ini',
                    Text(
                      '${safeFactor(c.volumes[c.selectedPump - 1]).toStringAsFixed(2)}×',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    '${c.volumes[c.selectedPump - 1].toStringAsFixed(0)} mL / 10 dtk • Standar 2.0 mL/detik',
                    style: TextStyle(color: muted(context), fontSize: 11),
                  ),
                ],
              ),
            ),
            gap,
            SoftBox(
              child: Row(
                children: [
                  Icon(Icons.timer_outlined, color: muted(context), size: 26),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      timerLabel(c.busy ? c.seconds : 10),
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                  StatusBadge(c.busy ? 'Menguji' : 'Siap Uji'),
                ],
              ),
            ),
            gap,
            PrimaryAction(
              'Jalankan Uji 10 Detik',
              icon: Icons.play_arrow_outlined,
              onPressed: c.busy || !c.canCalibrate
                  ? null
                  : () => c.test(c.selectedPump, duration: 10),
            ),
          ],
        ),
      ),
      gap,
      HydroCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'INPUT HASIL TAKARAN (ML)',
              style: TextStyle(
                color: muted(context),
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 22),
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
                    'Faktor Koreksi Baru',
                    StatusBadge(
                      '${safeFactor(c.volume).toStringAsFixed(2)}×',
                      color: const Color(0xFFD97706),
                    ),
                  ),
                  Text(
                    'Target 20 mL ÷ terukur ${c.volume.toStringAsFixed(0)} mL',
                    style: TextStyle(fontSize: 11, color: muted(context)),
                  ),
                ],
              ),
            ),
            gap,
            PrimaryAction(
              'Simpan Kalibrasi Pompa',
              onPressed: c.busy || !c.canCalibrate ? null : c.savePump,
            ),
          ],
        ),
      ),
      gap,
      HydroCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'RINGKASAN 4 POMPA DOSING',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: muted(context),
              ),
            ),
            gap,
            for (int i = 0; i < 4; i++) ...[
              if (i > 0) Divider(height: 20, color: border(context)),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Pompa ${AppController.pumpNames[i]} (R${i + 1})',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  StatusBadge(
                    '${c.volumes[i].round()} mL • ${safeFactor(c.volumes[i]).toStringAsFixed(2)}×',
                    neutral: i != c.selectedPump - 1,
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 24),
      Text(
        'Status Kalibrasi Terakhir',
        style: TextStyle(
          color: muted(context),
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
      const SizedBox(height: 10),
      InfoBanner(c.status, icon: Icons.check_circle_outline),
      gap,
      Text(
        c.live
            ? 'Perintah uji dan kalibrasi menunggu konfirmasi ESP32. Setelah selesai, kembalikan selang sebelum mengaktifkan sirkulasi.'
            : 'Simulasi: pompa nyata tidak dinyalakan.',
        textAlign: TextAlign.center,
        style: TextStyle(color: muted(context), fontSize: 10, height: 1.5),
      ),
    ],
  );
}

class _PumpChoice extends StatelessWidget {
  final int index;
  final AppController c;
  const _PumpChoice({required this.index, required this.c});
  @override
  Widget build(BuildContext context) {
    final selected = c.selectedPump == index;
    return OutlinedButton(
      onPressed: c.busy
          ? null
          : () {
              c.selectedPump = index;
              c.refresh();
            },
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.all(13),
        minimumSize: const Size(0, 68),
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
            child: Text(
              'Pompa ${AppController.pumpNames[index - 1]} (R$index)',
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                color: selected ? green(context) : muted(context),
              ),
            ),
          ),
          if (selected) ...[
            const SizedBox(width: 4),
            Icon(Icons.check_circle, size: 18, color: green(context)),
          ],
        ],
      ),
    );
  }
}
