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
      switchTheme: SwitchThemeData(
        thumbColor: const WidgetStatePropertyAll(Colors.white),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.primary
              : dark
              ? const Color(0xFF33443D)
              : const Color(0xFFE2E8F0),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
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
