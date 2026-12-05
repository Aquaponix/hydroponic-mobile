import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'hydro_widgets.dart';

class AppVersionText extends StatefulWidget {
  final String prefix;
  final String suffix;
  final TextAlign? textAlign;
  const AppVersionText({
    super.key,
    this.prefix = '',
    this.suffix = '',
    this.textAlign,
  });

  @override
  State<AppVersionText> createState() => _AppVersionTextState();
}

class _AppVersionTextState extends State<AppVersionText> {
  late final Future<String> _version = _loadVersion();

  Future<String> _loadVersion() async {
    try {
      final info = await PackageInfo.fromPlatform().timeout(
        const Duration(seconds: 2),
      );
      if (info.version.trim().isNotEmpty) return 'v${info.version.trim()}';
    } catch (_) {
      // Native plugins may be unavailable until the app is rebuilt.
    }
    try {
      final manifest = await rootBundle.loadString('pubspec.yaml');
      final version = RegExp(
        r'^version:\s*([^\s+#]+)',
        multiLine: true,
      ).firstMatch(manifest)?.group(1);
      if (version != null) return 'v$version';
    } catch (_) {
      // Keep the footer visible if build metadata cannot be loaded.
    }
    return 'Versi tidak tersedia';
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<String>(
    future: _version,
    builder: (context, snapshot) {
      final label = snapshot.data ?? 'Memuat versi…';
      return Text(
        '${widget.prefix}$label${widget.suffix}',
        textAlign: widget.textAlign,
        style: TextStyle(fontSize: 12, color: muted(context)),
      );
    },
  );
}
