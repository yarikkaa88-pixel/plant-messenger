import 'package:flutter/material.dart';

/// Дизайн-токены PLANT.
///
/// Плоская светлая схема: белые поверхности, серо-зелёный холст, один
/// насыщенный акцент. Градиентов и «свечения» нет — разделение дают границы
/// и контраст текста. Имена старых токенов сохранены, чтобы экраны собирались.
abstract final class PlantColors {
  // ───────────────────────── Фоны ────────────────────────────────
  /// Карточка, панель, пузырь входящего сообщения.
  static const lime = Color(0xFFFFFFFF);

  /// Мягкая заливка: поля ввода, чипы, сегменты.
  static const limeLight = Color(0xFFF2F5F3);

  /// Холст приложения и лента сообщений.
  static const chatBg = Color(0xFFEDF1EE);

  /// Подсветка строки списка.
  static const listTile = Color(0xFFF1F5F2);

  // ───────────────────────── Текст ───────────────────────────────
  static const darkGreen = Color(0xFF0F1A14);
  static const forest = Color(0xFF4A5A52);
  static const muted = Color(0xFF7C8B83);

  /// Разделитель-хэйрлайн.
  static const divider = Color(0xFFE2E8E4);

  // ───────────────────────── Акценты ─────────────────────────────
  static const button = Color(0xFF0E7C4A);
  static const header = Color(0xFF0E7C4A);
  static const accent = Color(0xFF0E7C4A);
  static const accentDeep = Color(0xFF0A5F39);
  static const accentSoft = Color(0xFFD9EEE3);
  static const mint = Color(0xFF22A05F);
  static const teal = Color(0xFF0E7C4A);
  static const gold = Color(0xFFB07C14);
  static const danger = Color(0xFFC6413B);

  /// Фон выбранного пункта.
  static const selected = Color(0xFFE4F2EA);

  // ─────────────── Семантические токены ─────────────────────────
  static const surface = Color(0xFFFFFFFF);
  static const surfaceMuted = Color(0xFFF2F5F3);
  static const hairline = Color(0xFFE2E8E4);
  static const ink = Color(0xFF0F1A14);
  static const inkSoft = Color(0xFF4A5A52);
  static const inkMuted = Color(0xFF7C8B83);
  static const brand = Color(0xFF0E7C4A);
  static const brandDeep = Color(0xFF0A5F39);
  static const brandBright = Color(0xFF22A05F);
  static const brandWash = Color(0xFFE4F2EA);

  // ───────────────────── Сообщения ───────────────────────────────
  /// Исходящий пузырь.
  static const bubbleSent = Color(0xFFDCF0E4);

  /// Входящий пузырь.
  static const bubbleReceived = Color(0xFFFFFFFF);

  /// Отметка «прочитано».
  static const readTick = Color(0xFF22A05F);

  static const inputBorder = Color(0xFF0E7C4A);
  static const pattern = Color(0x00000000);

  // ───────── Токены прошлых версий (оставлены для совместимости) ──
  static const glass = Color(0xFFFFFFFF);
  static const glassStrong = Color(0xFFFFFFFF);
  static const glassSoft = Color(0xFFF2F5F3);
  static const glassFaint = Color(0x00FFFFFF);
  static const glassBorder = Color(0xFFE2E8E4);
  static const glassBorderSoft = Color(0xFFE2E8E4);
  static const glassShadow = Color(0x00000000);

  static const onAccent = Colors.white;
  static const onGlass = darkGreen;

  // ─────────────── Градиенты (сведены к плоской заливке) ─────────
  /// Фон списков.
  static const aurora = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFBFCFB), Color(0xFFFBFCFB)],
  );

  /// Фон переписки.
  static const chatAurora = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [chatBg, chatBg],
  );

  static const cardGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [lime, lime],
  );

  static const sheetGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [lime, lime],
  );

  static const accentGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [brand, brand],
  );

  static const accentHairline = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x00000000), Color(0x00000000)],
  );

  static const bubbleSentGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [bubbleSent, bubbleSent],
  );

  static const bubbleReceivedGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [bubbleReceived, bubbleReceived],
  );

  /// Брендовый знак.
  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [brand, brand],
  );

  static const coinGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [gold, gold],
  );

  static const dangerGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [danger, danger],
  );

  // ───────────────────────── Тени ────────────────────────────────
  /// Тень уровня «поле/чип».
  static const shadowSoft = <BoxShadow>[];

  /// Тень карточки — не нужна, разделяет граница.
  static const shadowCard = <BoxShadow>[];

  static const shadowAccent = <BoxShadow>[];

  /// Тень «парящей» панели.
  static const shadowFloating = <BoxShadow>[];
}
