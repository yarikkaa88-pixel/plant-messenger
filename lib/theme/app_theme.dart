import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'plant_colors.dart';
import 'plant_motion.dart';

/// Тема приложения.
///
/// Material 3, светлая схема, один зелёный акцент. Здесь же подключён общий
/// переход между экранами, поэтому навигация плавная везде, включая
/// `MaterialPageRoute` в старом коде.
abstract final class AppTheme {
  static final ThemeData theme = _build();

  /// Приложение пока светлое; тёмная схема отдаёт ту же тему, чтобы
  /// системный режим не ломал цвета.
  static ThemeData get darkTheme => theme;

  static ThemeData _build() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: PlantColors.chatBg,
      canvasColor: PlantColors.chatBg,
      splashFactory: InkRipple.splashFactory,
      visualDensity: VisualDensity.standard,
    );

    final textTheme = GoogleFonts.nunitoTextTheme(base.textTheme).apply(
      bodyColor: PlantColors.ink,
      displayColor: PlantColors.ink,
    );

    return base.copyWith(
      textTheme: textTheme,
      colorScheme: const ColorScheme.light(
        primary: PlantColors.brand,
        onPrimary: Colors.white,
        primaryContainer: PlantColors.brandWash,
        onPrimaryContainer: PlantColors.brandDeep,
        secondary: PlantColors.brandBright,
        onSecondary: Colors.white,
        secondaryContainer: PlantColors.brandWash,
        onSecondaryContainer: PlantColors.brandDeep,
        surface: PlantColors.surface,
        onSurface: PlantColors.ink,
        surfaceContainerHighest: PlantColors.surfaceMuted,
        onSurfaceVariant: PlantColors.inkSoft,
        outline: PlantColors.hairline,
        outlineVariant: PlantColors.hairline,
        error: PlantColors.danger,
        onError: Colors.white,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: PlantPageTransitionsBuilder(),
          TargetPlatform.iOS: PlantPageTransitionsBuilder(),
          TargetPlatform.macOS: PlantPageTransitionsBuilder(),
          TargetPlatform.windows: PlantPageTransitionsBuilder(),
          TargetPlatform.linux: PlantPageTransitionsBuilder(),
          TargetPlatform.fuchsia: PlantPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: PlantColors.chatBg,
        surfaceTintColor: Colors.transparent,
        foregroundColor: PlantColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleMedium?.copyWith(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: PlantColors.ink,
        ),
        iconTheme: const IconThemeData(color: PlantColors.ink, size: 22),
      ),
      dividerTheme: const DividerThemeData(
        color: PlantColors.hairline,
        thickness: 1,
        space: 1,
      ),
      iconTheme: const IconThemeData(color: PlantColors.inkSoft, size: 22),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: PlantColors.brand,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          textStyle: textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: PlantColors.brand,
          textStyle: textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
            fontSize: 14.5,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: PlantColors.ink,
          side: const BorderSide(color: PlantColors.hairline),
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: PlantColors.ink,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: Colors.white,
          fontSize: 14.5,
        ),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: PlantColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: PlantColors.ink,
        ),
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          fontSize: 15,
          color: PlantColors.inkSoft,
          height: 1.35,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: PlantColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        modalBackgroundColor: PlantColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: PlantColors.brand,
        linearTrackColor: PlantColors.surfaceMuted,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: PlantColors.surfaceMuted,
        hintStyle: textTheme.bodyMedium?.copyWith(
          fontSize: 15,
          color: PlantColors.inkMuted,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: PlantColors.brand, width: 1.6),
        ),
      ),
    );
  }
}
