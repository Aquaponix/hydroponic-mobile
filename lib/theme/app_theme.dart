import 'package:flutter/material.dart';

import 'app_colors.dart';

class AppTheme {
  static ThemeData build(bool dark) {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.lightPrimary,
          brightness: dark ? Brightness.dark : Brightness.light,
        ).copyWith(
          primary: dark ? AppColors.darkPrimary : AppColors.lightPrimary,
          onPrimary: dark ? const Color(0xFFF8FAFC) : Colors.white,
          surface: dark ? AppColors.darkSurface : AppColors.lightSurface,
          onSurface: dark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A),
        );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: dark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
      fontFamily: 'Inter',
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: const WidgetStatePropertyAll(Colors.white),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? (dark ? const Color(0xFF22C55E) : scheme.primary)
              : dark
              ? const Color(0xFF33443D)
              : const Color(0xFFCBD5E1),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: dark
            ? const Color(0xFF1D3529)
            : const Color(0xFFDCFCE7),
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? (dark ? const Color(0xFF4ADE80) : const Color(0xFF15803D))
                : (dark ? const Color(0xFF94A3B8) : const Color(0xFF475569)),
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 22,
            color: states.contains(WidgetState.selected)
                ? (dark ? const Color(0xFF4ADE80) : const Color(0xFF15803D))
                : (dark ? const Color(0xFF94A3B8) : const Color(0xFF475569)),
          ),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surface,
        margin: const EdgeInsets.only(bottom: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: dark ? const Color(0xFF22332D) : const Color(0xFFE2E8F0),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(double.infinity, 50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }
}
