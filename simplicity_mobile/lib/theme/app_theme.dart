import 'package:flutter/material.dart';

import 'app_colors.dart';

class AppTheme {
  AppTheme._();

  static ThemeData build({Brightness brightness = Brightness.dark}) {
    final baseTextTheme = ThemeData(
      brightness: brightness,
    ).textTheme.apply(fontFamily: 'Barlow');
    const titleWeight = FontWeight.w700;
    final isDark = brightness == Brightness.dark;

    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: brightness,
        ).copyWith(
          primary: AppColors.primary,
          secondary: AppColors.primaryAccent,
          surface: AppColors.surface,
          error: AppColors.danger,
          onPrimary: AppColors.textPrimary,
          onSecondary: AppColors.textPrimary,
          onSurface: AppColors.textPrimary,
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: isDark ? AppColors.scaffold : const Color(0xFFF7F7F8),
      fontFamily: 'Barlow',
      textTheme: baseTextTheme.copyWith(
        headlineLarge: baseTextTheme.headlineLarge?.copyWith(
          fontWeight: titleWeight,
        ),
        headlineMedium: baseTextTheme.headlineMedium?.copyWith(
          fontWeight: titleWeight,
        ),
        headlineSmall: baseTextTheme.headlineSmall?.copyWith(
          fontWeight: titleWeight,
        ),
        titleLarge: baseTextTheme.titleLarge?.copyWith(fontWeight: titleWeight),
        titleMedium: baseTextTheme.titleMedium?.copyWith(
          fontWeight: titleWeight,
        ),
        titleSmall: baseTextTheme.titleSmall?.copyWith(fontWeight: titleWeight),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: ZoomPageTransitionsBuilder(),
          TargetPlatform.iOS: ZoomPageTransitionsBuilder(),
          TargetPlatform.macOS: ZoomPageTransitionsBuilder(),
          TargetPlatform.windows: ZoomPageTransitionsBuilder(),
          TargetPlatform.linux: ZoomPageTransitionsBuilder(),
        },
      ),
      dialogTheme: const DialogThemeData(backgroundColor: AppColors.surface),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.surface,
        contentTextStyle: baseTextTheme.bodyMedium?.copyWith(
          color: AppColors.textPrimary,
          fontFamily: 'Barlow',
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.textPrimary,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          side: BorderSide(
            color: AppColors.textPrimary.withValues(alpha: 0.12),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.controlFill,
        hintStyle: const TextStyle(
          fontFamily: 'Barlow',
          color: AppColors.textHint,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: AppColors.textPrimary.withValues(alpha: 0.08),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.primary),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: AppColors.textPrimary.withValues(alpha: 0.08),
          ),
        ),
      ),
    );
  }
}
