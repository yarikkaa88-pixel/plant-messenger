import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'plant_colors.dart';

/// Типографика PLANT.
///
/// Один шрифт (Nunito), спокойная шкала и плотные заголовки. Крупные размеры
/// держим только для заголовков экранов — остальное в диапазоне 11–17.
abstract final class PlantText {
  /// Крупный заголовок экрана.
  static TextStyle display({
    double size = 28,
    Color color = PlantColors.ink,
    double letterSpacing = -0.4,
    FontWeight weight = FontWeight.w800,
  }) =>
      GoogleFonts.nunito(
        fontSize: size,
        fontWeight: weight,
        letterSpacing: letterSpacing,
        color: color,
        height: 1.15,
      );

  /// Заголовок строки списка.
  static TextStyle title({
    double size = 16.5,
    Color color = PlantColors.ink,
    FontWeight weight = FontWeight.w700,
  }) =>
      GoogleFonts.nunito(
        fontSize: size,
        fontWeight: weight,
        color: color,
        letterSpacing: -0.1,
        height: 1.25,
      );

  /// Название в шапке чата.
  static TextStyle header({
    double size = 17,
    Color color = PlantColors.ink,
  }) =>
      GoogleFonts.nunito(
        fontSize: size,
        fontWeight: FontWeight.w700,
        color: color,
        letterSpacing: -0.2,
        height: 1.2,
      );

  /// Обычный текст.
  static TextStyle body({
    double size = 15.5,
    Color color = PlantColors.ink,
    FontWeight weight = FontWeight.w400,
    double height = 1.35,
  }) =>
      GoogleFonts.nunito(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height,
      );

  /// Подпись/вторичный текст.
  static TextStyle caption({
    double size = 13.5,
    Color color = PlantColors.inkMuted,
    FontWeight weight = FontWeight.w500,
  }) =>
      GoogleFonts.nunito(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: 1.3,
      );

  /// Мелкая метка: таймстемпы, счётчики, бейджи.
  static TextStyle micro({
    double size = 11.5,
    Color color = PlantColors.inkMuted,
    FontWeight weight = FontWeight.w600,
  }) =>
      GoogleFonts.nunito(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: 1.2,
      );

  /// Текст на кнопках.
  static TextStyle button({
    double size = 15.5,
    Color color = PlantColors.onAccent,
  }) =>
      GoogleFonts.nunito(
        fontSize: size,
        fontWeight: FontWeight.w700,
        color: color,
        letterSpacing: 0,
      );

  /// Подпись в нижней навигации.
  static TextStyle nav({bool selected = false}) => GoogleFonts.nunito(
        fontSize: 10.5,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
        color: selected ? PlantColors.brand : PlantColors.inkMuted,
        letterSpacing: 0,
      );
}
