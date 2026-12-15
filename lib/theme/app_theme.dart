import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'plant_colors.dart';

/// Централизованная тема PLANT в стиле Telegram.
///
/// Плоские белые поверхности, зелёный акцент и разделители-
/// хэйрлайны — как в светлой теме Telegram.
abstract final class AppTheme {
  /// Основная (светлая) тема приложения.
  static final ThemeData theme = _buildTheme();

  /// Тёмная тема — Telegram-тёмная с зелёным акцентом.
  static final ThemeData darkTheme = _buildTheme(brightness: Brightness.dark);

  static ThemeData _buildTheme({Brightness brightness = Brightness.light}) {
    final isDark = brightness == Brightness.dark;
    final background = isDark ? const Color(0xFF17212B) : PlantColors.lime;
    final surface = isDark ? const Color(0xFF1E2A33) : PlantColors.lime;
    final onSurface = isDark ? const Color(0xFFF5F5F5) : PlantColors.darkGreen;
    final divider = isDark ? const Color(0xFF2A3944) : PlantColors.divider;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: background,
      canvasColor: Colors.transparent,
      splashFactory: InkRipple.splashFactory,
      dividerColor: divider,
      colorScheme: ColorScheme.fromSeed(
        seedColor: PlantColors.accent,
        brightness: brightness,
        primary: PlantColors.accent,
        onPrimary: PlantColors.onAccent,
        secondary: PlantColors.accent,
        onSecondary: PlantColors.onAccent,
        tertiary: PlantColors.accentDeep,
        surface: surface,
        onSurface: onSurface,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: isDark ? const Color(0xFF1E2A33) : PlantColors.lime,
        foregroundColor: onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: isDark ? const Color(0xFF1E2A33) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
