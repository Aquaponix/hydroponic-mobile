import 'package:flutter/material.dart';

import 'hydro_widgets.dart';

/// Samples and thresholds share the same numeric scale; humidity uses its own axis.
class TrendChart extends StatelessWidget {
  final List<double?> values;
  final List<double?>? secondary;
  final double min, max;
  final Color color;
  final List<String> times;
  final List<int>? timestamps;
  final double? target;
  final bool ph;
  const TrendChart({
    super.key,
    required this.values,
    required this.min,
    required this.max,
    required this.color,
    required this.times,
    this.timestamps,
    this.secondary,
    this.target,
    this.ph = false,
  });
  @override
  Widget build(BuildContext context) => Semantics(
    label: ph
        ? 'Grafik pH, zona ideal 5.65 sampai 6.35'
        : secondary != null
        ? 'Grafik suhu dan kelembapan'
        : 'Grafik TDS, target $target ppm',
    child: SizedBox(
      height: 190,
      width: double.infinity,
      child: CustomPaint(
        painter: _TrendPainter(
          values: values,
          secondary: secondary,
          min: min,
          max: max,
          color: color,
          times: times,
          timestamps: timestamps,
          target: target,
          ph: ph,
          text: muted(context),
          grid: border(context),
        ),
      ),
    ),
  );
}

class _TrendPainter extends CustomPainter {
  final List<double?> values;
  final List<double?>? secondary;
  final double min, max;
  final Color color, text, grid;
  final List<String> times;
  final List<int>? timestamps;
  final double? target;
  final bool ph;
  _TrendPainter({
    required this.values,
    required this.min,
    required this.max,
    required this.color,
    required this.times,
    this.timestamps,
    required this.text,
    required this.grid,
    this.secondary,
    this.target,
    this.ph = false,
  });
  void label(Canvas c, String s, Offset p, {Color? ink, bool right = false}) {
    final t = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(fontFamily: 'Inter', fontSize: 9, color: ink ?? text),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    t.paint(c, Offset(right ? p.dx - t.width : p.dx, p.dy));
  }

  @override
  void paint(Canvas c, Size s) {
    final r = Rect.fromLTRB(
      32,
      12,
      s.width - (secondary == null ? 8 : 31),
      s.height - 30,
    );
    double y(double n) => r.bottom - (n - min) / (max - min) * r.height;
    void dashed(double at, Color ink) {
      final p = Paint()
        ..color = ink
        ..strokeWidth = 1;
      for (double x = r.left; x < r.right; x += 7) {
        c.drawLine(
          Offset(x, at),
          Offset((x + 4).clamp(r.left, r.right), at),
          p,
        );
      }
    }

    if (ph) {
      c.drawRect(
        Rect.fromLTRB(r.left, y(6.35), r.right, y(5.65)),
        Paint()..color = color.withValues(alpha: .09),
      );
      dashed(y(6.35), color.withValues(alpha: .5));
      dashed(y(5.65), color.withValues(alpha: .5));
    }
    for (int i = 0; i < 4; i++) {
      final n = min + (max - min) * i / 3;
      dashed(y(n), grid);
      label(
        c,
        ph ? n.toStringAsFixed(1) : n.round().toString(),
        Offset(r.left - 6, y(n) - 5),
        right: true,
      );
      if (secondary != null) {
        label(
          c,
          '${(40 + i * 15)}%',
          Offset(r.right + 4, y(n) - 5),
          ink: const Color(0xFF0284C7),
        );
      }
    }
    if (target != null) {
      dashed(y(target!).clamp(r.top, r.bottom), color.withValues(alpha: .7));
    }
    void series(
      List<double?> data,
      Color ink,
      double low,
      double high,
      bool fill,
    ) {
      final path = Path();
      Offset? previous;
      for (var i = 0; i < data.length; i++) {
        final value = data[i];
        if (value == null || !value.isFinite) {
          previous = null;
          continue;
        }
        final stamps = timestamps;
        final fraction =
            stamps != null &&
                stamps.length == data.length &&
                stamps.last > stamps.first
            ? (stamps[i] - stamps.first) / (stamps.last - stamps.first)
            : data.length == 1
            ? 0.5
            : i / (data.length - 1);
        final point = Offset(
          r.left + r.width * fraction,
          r.bottom - (value - low) / (high - low) * r.height,
        );
        if (previous == null) {
          path.moveTo(point.dx, point.dy);
        } else {
          final middle = (previous.dx + point.dx) / 2;
          path.cubicTo(
            middle,
            previous.dy,
            middle,
            point.dy,
            point.dx,
            point.dy,
          );
        }
        c.drawCircle(point, 2, Paint()..color = ink);
        previous = point;
      }
      c.drawPath(
        path,
        Paint()
          ..color = ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.3,
      );
    }

    c.save();
    c.clipRect(r.inflate(4));
    series(values, color, min, max, secondary == null);
    if (secondary != null) {
      series(secondary!, const Color(0xFF0284C7), 40, 85, false);
    }
    c.restore();
    for (int i = 0; i < times.length; i++) {
      label(
        c,
        times[i],
        Offset(
          r.left + r.width * (times.length == 1 ? 0.5 : i / (times.length - 1)),
          s.height - 13,
        ),
        right: i == times.length - 1,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TrendPainter old) =>
      old.values != values ||
      old.text != text ||
      old.target != target ||
      old.times != times;
}
