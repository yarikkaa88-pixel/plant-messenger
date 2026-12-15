import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'plant_colors.dart';

/// Типографика PLANT в стиле Telegram.
///
/// Единый шрифт интерфейса (Nunito), плотные тяжёлые заголовки
/// без засечек и без декоративного трекинга.
abstract final class PlantText {
  /// Крупный заголовок экрана (как «Telegram» в шапке).
  static TextStyle display({
    double size = 26,
    Color color = PlantColors.darkGreen,
    double letterSpacing = -0.2,
    FontWeight weight = FontWeight.w700,
  }) =>
      GoogleFonts.nunito(
        fontSize: size,
        fontWeight: weight,
        letterSpacing: letterSpacing,
        color: color,
        height: 1.15,
      );

  /// Заголовок строки списка (имя чата/контакта).
  static TextStyle title({
    double size = 16.5,
    Color color = PlantColors.darkGreen,
    FontWeight weight = FontWeight.w700,
  }) =>
      GoogleFonts.nunito(
        fontSize: size,
        fontWeight: weight,
        color: color,
        letterSpacing: 0,
        height: 1.2,
      );

  /// Название в шапке чата.
  static TextStyle header({
    double size = 16.5,
    Color color = PlantColors.darkGreen,
  }) =>
      GoogleFonts.nunito(
        fontSize: size,
        fontWeight: FontWeight.w700,
        color: color,
        letterSpacing: 0,
      );

  /// Обычный текст.
  static TextStyle body({
    double size = 15,
    Color color = PlantColors.darkGreen,
    FontWeight weight = FontWeight.w400,
    double height = 1.3,
  }) =>
      GoogleFonts.nunito(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height,
      );

  /// Подпись/вторичный текст (последнее сообщение в списке).
  static TextStyle caption({
    double size = 14,
    Color color = PlantColors.muted,
    FontWeight weight = FontWeight.w400,
  }) =>
      GoogleFonts.nunito(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: 1.25,
      );

  /// Мелкая метка (таймстемпы, счётчики).
  static TextStyle micro({
    double size = 12,
    Color color = PlantColors.muted,
    FontWeight weight = FontWeight.w400,
  }) =>
      GoogleFonts.nunito(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: 1.1,
      );

  /// Текст на кнопках (без капса и трекинга — как в Telegram).
  static TextStyle button({
    double size = 15.5,
    Color color = PlantColors.onAccent,
  }) =>
      GoogleFonts.nunito(
        fontSize: size,
        fontWeight: FontWeight.w600,
        color: color,
        letterSpacing: 0,
      );

  /// Подпись в навигации (компактная, как в нижнем баре Telegram).
  static TextStyle nav({bool selected = false}) => GoogleFonts.nunito(
        fontSize: 10.5,
        fontWeight: FontWeight.w600,
        color: selected ? PlantColors.accent : PlantColors.muted,
        letterSpacing: 0,
      );
}
