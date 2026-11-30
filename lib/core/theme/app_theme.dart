import 'package:flutter/material.dart';

class AppColors {
  AppColors._();
  static const primary = Color(0xFF176B45);
  static const sage = Color(0xFFDDEBE1);
  static const ivory = Color(0xFFF8F8F3);
  static const surface = Color(0xFFFFFFFF);
  static const text = Color(0xFF202820);
  static const textSecondary = Color(0xFF747B74);
  static const warning = Color(0xFFE8A23A);
  static const danger = Color(0xFFD94B4B);
  static const success = Color(0xFF238653);
  static const border = Color(0xFFE4E8E2);
  static const dangerSoft = Color(0xFFFBE9E9);
  static const warningSoft = Color(0xFFFDF3E3);
  static const offlineGrey = Color(0xFF9AA19A);
}

class AppSpace {
  AppSpace._();
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
}

class AppTheme {
  AppTheme._();

  /// Noto Sans is the stock fallback for Devanagari and Kannada on Android,
  /// so we prefer it by name and fall back to platform Noto families.
  static const _fontFallback = [
    'Noto Sans',
    'Noto Sans Devanagari',
    'Noto Sans Kannada',
    'Roboto',
  ];

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      secondary: AppColors.sage,
      surface: AppColors.surface,
      error: AppColors.danger,
      brightness: Brightness.light,
    );
    const baseText = TextStyle(
      color: AppColors.text,
      fontFamily: 'Noto Sans',
      fontFamilyFallback: _fontFallback,
    );
    final textTheme = TextTheme(
      headlineLarge: baseText.copyWith(fontSize: 30, fontWeight: FontWeight.w700),
      headlineMedium: baseText.copyWith(fontSize: 26, fontWeight: FontWeight.w700),
      headlineSmall: baseText.copyWith(fontSize: 22, fontWeight: FontWeight.w700),
      titleLarge: baseText.copyWith(fontSize: 20, fontWeight: FontWeight.w700),
      titleMedium: baseText.copyWith(fontSize: 18, fontWeight: FontWeight.w600),
      titleSmall: baseText.copyWith(fontSize: 16, fontWeight: FontWeight.w600),
      bodyLarge: baseText.copyWith(fontSize: 18, height: 1.4),
      bodyMedium: baseText.copyWith(fontSize: 16, height: 1.4),
      bodySmall: baseText.copyWith(
          fontSize: 14, color: AppColors.textSecondary, height: 1.35),
      labelLarge: baseText.copyWith(fontSize: 17, fontWeight: FontWeight.w700),
      labelMedium: baseText.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
      labelSmall: baseText.copyWith(
          fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.ivory,
      fontFamily: 'Noto Sans',
      fontFamilyFallback: _fontFallback,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.ivory,
        foregroundColor: AppColors.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 56),
          textStyle: textTheme.labelLarge,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 52),
          textStyle: textTheme.labelLarge,
          foregroundColor: AppColors.primary,
          side: const BorderSide(color: AppColors.primary, width: 1.5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          textStyle: textTheme.labelLarge,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surface,
        selectedColor: AppColors.sage,
        side: const BorderSide(color: AppColors.border),
        labelStyle: textTheme.labelMedium,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.sage,
        height: 72,
        labelTextStyle: WidgetStatePropertyAll(textTheme.labelMedium),
        iconTheme: const WidgetStatePropertyAll(
            IconThemeData(size: 28, color: AppColors.text)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.border),
        ),
      ),
      dividerTheme: const DividerThemeData(color: AppColors.border, space: 1),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    );
  }
}
