import 'dart:math' as math;

import 'package:flutter/material.dart';

Color muted(BuildContext c) => Theme.of(c).brightness == Brightness.dark
    ? const Color(0xFF94A3B8)
    : const Color(0xFF64748B);
Color border(BuildContext c) => Theme.of(c).brightness == Brightness.dark
    ? const Color(0xFF22332D)
    : const Color(0xFFE2E8F0);
Color subtle(BuildContext c) => Theme.of(c).brightness == Brightness.dark
    ? const Color(0xFF1A2723)
    : const Color(0xFFEEF3F0);
Color green(BuildContext c) => Theme.of(c).brightness == Brightness.dark
    ? const Color(0xFF4ADE80)
    : const Color(0xFF008037);
const gap = SizedBox(height: 16);

class HydroCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const HydroCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: border(context)),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: .035),
          blurRadius: 5,
          offset: const Offset(0, 2),
        ),
      ],
    ),
    child: child,
  );
}

class SoftBox extends StatelessWidget {
  final Widget child;
  final Color? color;
  const SoftBox({super.key, required this.child, this.color});
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: color ?? subtle(context),
      borderRadius: BorderRadius.circular(12),
    ),
    child: child,
  );
}

class StatusBadge extends StatelessWidget {
  final String text;
  final Color? color;
  final bool neutral;
  final IconData? icon;
  const StatusBadge(
    this.text, {
    super.key,
    this.color,
    this.neutral = false,
    this.icon,
  });
  @override
  Widget build(BuildContext context) {
    final ink = color ?? (neutral ? muted(context) : green(context));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: neutral
            ? subtle(context)
            : color == null && Theme.of(context).brightness == Brightness.light
            ? const Color(0xFFDCFCE7)
            : ink.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: ink),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
              color: ink,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class CardHeading extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? trailing;
  final Color? color;
  const CardHeading(
    this.title, {
    super.key,
    this.subtitle,
    this.icon,
    this.trailing,
    this.color,
  });
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (icon != null) ...[
        IconTile(icon!, color: color),
        const SizedBox(width: 10),
      ],
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                letterSpacing: -.4,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(
                subtitle!,
                style: TextStyle(
                  fontSize: 12,
                  color: muted(context),
                  height: 1.4,
                ),
              ),
            ],
          ],
        ),
      ),
      if (trailing != null) ...[const SizedBox(width: 8), trailing!],
    ],
  );
}

class IconTile extends StatelessWidget {
  final IconData icon;
  final Color? color;
  final double size;
  const IconTile(this.icon, {super.key, this.color, this.size = 36});
  @override
  Widget build(BuildContext context) {
    final ink = color ?? green(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: ink.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Icon(icon, size: size * .58, color: ink),
    );
  }
}

class InfoBanner extends StatelessWidget {
  final String text;
  final IconData icon;
  final bool success;
  const InfoBanner(
    this.text, {
    super.key,
    this.icon = Icons.info_outline,
    this.success = false,
  });
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: green(context).withValues(alpha: .07),
      border: Border.all(color: green(context).withValues(alpha: .2)),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          success ? Icons.verified_user : icon,
          color: green(context),
          size: 22,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.5,
              color: success ? green(context) : muted(context),
              fontWeight: success ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ],
    ),
  );
}

class PrimaryAction extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData icon;
  const PrimaryAction(
    this.label, {
    super.key,
    required this.onPressed,
    this.icon = Icons.save_outlined,
  });
  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: onPressed,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 20),
          const SizedBox(width: 9),
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    ),
  );
}

class DetailRow extends StatelessWidget {
  final String label;
  final Widget value;
  const DetailRow(this.label, this.value, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(fontSize: 12, color: muted(context)),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Align(alignment: Alignment.centerRight, child: value),
        ),
      ],
    ),
  );
}

class NumberControl extends StatefulWidget {
  final String label, unit;
  final double value, min, max, step;
  final ValueChanged<double> onChanged;
  final bool slider;
  const NumberControl({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.onChanged,
    this.unit = '',
    this.slider = false,
  });
  @override
  State<NumberControl> createState() => _NumberControlState();
}

class _NumberControlState extends State<NumberControl> {
  late final TextEditingController input;

  String get formatted => widget.value.toStringAsFixed(widget.step < 1 ? 2 : 0);
  @override
  void initState() {
    super.initState();
    input = TextEditingController(text: formatted);
  }

  @override
  void didUpdateWidget(covariant NumberControl old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value &&
        double.tryParse(input.text.replaceAll(',', '.')) != widget.value) {
      input.text = formatted;
    }
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  String? validate(String? text) {
    final n = double.tryParse((text ?? '').replaceAll(',', '.'));
    if (n == null || !n.isFinite || n < widget.min || n > widget.max) {
      return '${widget.min}–${widget.max} ${widget.unit}';
    }
    if (widget.step >= 1 && n != n.roundToDouble()) {
      return 'Gunakan bilangan bulat';
    }
    return null;
  }

  void setValue(double value) {
    input.text = value.toStringAsFixed(widget.step < 1 ? 2 : 0);
    widget.onChanged(value);
  }

  Widget valueInput() => TextFormField(
    key: ValueKey('input-${widget.label}'),
    controller: input,
    textAlign: TextAlign.center,
    keyboardType: TextInputType.numberWithOptions(decimal: widget.step < 1),
    textInputAction: TextInputAction.done,
    style: TextStyle(
      fontSize: widget.slider ? 19 : 22,
      fontWeight: FontWeight.w700,
    ),
    decoration: InputDecoration(
      isDense: true,
      filled: true,
      fillColor: subtle(context),
      suffixText: widget.unit,
      hintText: widget.label,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      suffixStyle: TextStyle(fontSize: 13, color: muted(context)),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: border(context)),
      ),
    ),
    validator: validate,
    autovalidateMode: AutovalidateMode.onUserInteraction,
    onChanged: (s) {
      if (validate(s) == null) {
        widget.onChanged(double.parse(s.replaceAll(',', '.')));
      }
    },
  );

  Widget adjust(IconData icon, double delta) => SizedBox(
    width: 44,
    height: 44,
    child: OutlinedButton(
      style: OutlinedButton.styleFrom(
        padding: EdgeInsets.zero,
        side: BorderSide(color: border(context)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      onPressed: () =>
          setValue((widget.value + delta).clamp(widget.min, widget.max)),
      child: Icon(
        icon,
        size: 22,
        color: Theme.of(context).colorScheme.onSurface,
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              widget.label,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
          ),
          if (widget.slider) SizedBox(width: 140, child: valueInput()),
        ],
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          adjust(Icons.remove, -widget.step),
          const SizedBox(width: 10),
          Expanded(
            child: widget.slider
                ? SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 5,
                      inactiveTrackColor: subtle(context),
                      thumbColor: Theme.of(context).colorScheme.primary,
                      thumbSize: const WidgetStatePropertyAll(Size(20, 20)),
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 9,
                        elevation: 0,
                        pressedElevation: 0,
                      ),
                      overlayShape: const RoundSliderOverlayShape(
                        overlayRadius: 16,
                      ),
                    ),
                    child: Slider(
                      value: widget.value,
                      min: widget.min,
                      max: widget.max,
                      divisions: ((widget.max - widget.min) / widget.step)
                          .round(),
                      onChanged: setValue,
                    ),
                  )
                : valueInput(),
          ),
          const SizedBox(width: 10),
          adjust(Icons.add, widget.step),
        ],
      ),
    ],
  );
}

class Segments extends StatelessWidget {
  final List<String> labels;
  final List<IconData>? icons;
  final int selected;
  final ValueChanged<int> onChanged;
  const Segments({
    super.key,
    required this.labels,
    this.icons,
    required this.selected,
    required this.onChanged,
  });
  @override
  Widget build(BuildContext context) => HydroCard(
    padding: const EdgeInsets.all(5),
    child: Row(
      children: [
        for (int i = 0; i < labels.length; i++)
          Expanded(
            child: Material(
              color: selected == i
                  ? Theme.of(context).colorScheme.primary
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => onChanged(i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 14,
                    horizontal: 3,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (icons != null) ...[
                        Icon(
                          icons![i],
                          size: 17,
                          color: selected == i
                              ? Theme.of(context).colorScheme.onPrimary
                              : muted(context),
                        ),
                        const SizedBox(width: 5),
                      ],
                      Flexible(
                        child: Text(
                          labels[i],
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: selected == i
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: selected == i
                                ? Theme.of(context).colorScheme.onPrimary
                                : muted(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class HydroLogo extends StatelessWidget {
  static const assetPath = 'assets/images/hidroponik_logo.png';
  final double size;
  const HydroLogo({super.key, this.size = 38});
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    padding: EdgeInsets.all(size * .08),
    decoration: BoxDecoration(
      color: const Color(0xFFDCFCE7),
      borderRadius: BorderRadius.circular(size * .28),
    ),
    child: Image.asset(
      assetPath,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      cacheWidth: (size * math.max(2, MediaQuery.devicePixelRatioOf(context)))
          .ceil(),
      semanticLabel: 'Logo Hidroponik Pintar',
    ),
  );
}

class GoogleMark extends StatelessWidget {
  const GoogleMark({super.key});
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 22,
    height: 22,
    child: CustomPaint(painter: _GooglePainter()),
  );
}

class _GooglePainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final r = Rect.fromLTWH(2, 2, s.width - 4, s.height - 4);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5;
    for (final part in [
      (const Color(0xFF4285F4), -.15, 1.0),
      (const Color(0xFF34A853), .85, 1.7),
      (const Color(0xFFFBBC05), 2.55, 1.1),
      (const Color(0xFFEA4335), 3.65, 1.8),
    ]) {
      p.color = part.$1;
      c.drawArc(r, part.$2, part.$3, false, p);
    }
    p.color = const Color(0xFF4285F4);
    c.drawLine(
      Offset(s.width / 2, s.height / 2),
      Offset(s.width - 1, s.height / 2),
      p,
    );
    c.drawLine(
      Offset(s.width - 2, s.height / 2),
      Offset(s.width - 2, s.height * .7),
      p,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class ProfileAvatar extends StatelessWidget {
  final double radius;
  const ProfileAvatar({super.key, this.radius = 18});
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Foto profil kosong',
    child: CircleAvatar(
      radius: radius + 2,
      backgroundColor: subtle(context),
      child: Icon(
        Icons.person_outline_rounded,
        size: radius * 1.3,
        color: muted(context),
      ),
    ),
  );
}

Future<void> showInformation(BuildContext context, String title, String body) =>
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    );

String timerLabel(int seconds) =>
    '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
double safeFactor(double volume) => 20 / math.max(volume, 1);
