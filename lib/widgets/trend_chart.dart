import 'dart:math' as math;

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
  final String? semanticsLabel;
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
    this.semanticsLabel,
  });

  String get _defaultSemanticsLabel {
    if (ph) {
      final center = target ?? 6.0;
      return 'Grafik pH, zona ideal ${(center - 0.35).toStringAsFixed(2)} sampai ${(center + 0.35).toStringAsFixed(2)}';
    }
    if (secondary != null) return 'Grafik suhu dan kelembapan';
    if (target != null) return 'Grafik TDS, target ${target!.round()} ppm';
    return 'Grafik tren sensor';
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: semanticsLabel ?? _defaultSemanticsLabel,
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
          secondaryColor: infoBlue(context),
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
  final Color color, secondaryColor, text, grid;
  final List<String> times;
  final List<int>? timestamps;
  final double? target;
  final bool ph;
  _TrendPainter({
    required this.values,
    required this.min,
    required this.max,
    required this.color,
    required this.secondaryColor,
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
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 10.5,
          color: ink ?? text,
          fontFeatures: tabularFigures,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    t.paint(c, Offset(right ? p.dx - t.width : p.dx, p.dy));
  }

  (double, double) _secondaryRange() {
    double low = 40;
    double high = 85;
    final data = secondary;
    if (data != null) {
      for (final value in data) {
        if (value == null || !value.isFinite) continue;
        if (value < low) low = (value / 10).floor() * 10.0;
        if (value > high) high = (value / 10).ceil() * 10.0;
      }
    }
    low = low.clamp(0.0, 100.0);
    high = high.clamp(low + 1, 100.0);
    return (low, high);
  }

  @override
  void paint(Canvas c, Size s) {
    final r = Rect.fromLTRB(
      36,
      12,
      s.width - (secondary == null ? 10 : 36),
      s.height - 30,
    );
    final span = max > min ? max - min : 1.0;
    double y(double n) => r.bottom - (n - min) / span * r.height;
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
      final center = target ?? 6.0;
      final lowBand = (center - 0.35).clamp(min, max);
      final highBand = (center + 0.35).clamp(min, max);
      c.drawRect(
        Rect.fromLTRB(r.left, y(highBand), r.right, y(lowBand)),
        Paint()..color = color.withValues(alpha: .09),
      );
      dashed(y(highBand), color.withValues(alpha: .5));
      dashed(y(lowBand), color.withValues(alpha: .5));
    }
    final (secLow, secHigh) = _secondaryRange();
    for (int i = 0; i < 4; i++) {
      final n = min + span * i / 3;
      dashed(y(n), grid);
      label(
        c,
        ph ? n.toStringAsFixed(1) : n.round().toString(),
        Offset(r.left - 6, y(n) - 5),
        right: true,
      );
      if (secondary != null) {
        final humLabel = (secLow + (secHigh - secLow) * i / 3).round();
        label(
          c,
          '$humLabel%',
          Offset(r.right + 5, y(n) - 6),
          ink: secondaryColor,
        );
      }
    }
    if (target != null && !ph) {
      dashed(y(target!).clamp(r.top, r.bottom), color.withValues(alpha: .7));
    }
    void series(List<double?> data, Color ink, double low, double high) {
      final path = Path();
      final dotPaint = Paint()..color = ink;
      final seriesSpan = math.max(high - low, 1e-6);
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
          r.bottom - (value - low) / seriesSpan * r.height,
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
        c.drawCircle(point, 2, dotPaint);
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
    series(values, color, min, max);
    if (secondary != null) {
      series(secondary!, secondaryColor, secLow, secHigh);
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
      old.secondary != secondary ||
      old.timestamps != timestamps ||
      old.min != min ||
      old.max != max ||
      old.color != color ||
      old.secondaryColor != secondaryColor ||
      old.text != text ||
      old.grid != grid ||
      old.target != target ||
      old.ph != ph ||
      old.times != times;
}
