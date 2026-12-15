import 'package:flutter/material.dart';

/// Дизайн-токены PLANT.
///
/// Одна зелёная семья плюс нейтрали: поверхности идут слоями (фон → карточка →
/// поле), границы — тонкие, тени — почти незаметные. Имена старых токенов
/// сохранены, чтобы экраны продолжали собираться.
abstract final class PlantColors {
  // ───────────────────────── Фоны ────────────────────────────────
  /// Карточка, панель, пузырь входящего сообщения.
  static const lime = Color(0xFFFFFFFF);

  /// Мягкая заливка: поля ввода, чипы, сегменты.
  static const limeLight = Color(0xFFEEF3F0);

  /// Фон приложения и ленты сообщений.
  static const chatBg = Color(0xFFF4F7F5);

  /// Подсветка строки списка.
  static const listTile = Color(0xFFF0F6F2);

  // ───────────────────────── Текст ───────────────────────────────
  static const darkGreen = Color(0xFF0E1F17);
  static const forest = Color(0xFF4E635A);
  static const muted = Color(0xFF86988F);

  /// Разделитель-хэйрлайн.
  static const divider = Color(0xFFE3EAE6);

  // ───────────────────────── Акценты ─────────────────────────────
  static const button = Color(0xFF0E8F55);
  static const header = Color(0xFF0E8F55);
  static const accent = Color(0xFF0E8F55);
  static const accentDeep = Color(0xFF0A7A48);
  static const accentSoft = Color(0xFFCDEBD8);
  static const mint = Color(0xFF2FBF7B);
  static const teal = Color(0xFF0E8F55);
  static const gold = Color(0xFFC8901F);
  static const danger = Color(0xFFD64545);

  /// Фон выбранного пункта.
  static const selected = Color(0xFFE7F6EC);

  // ─────────────── Семантические токены (новый слой) ─────────────
  static const surface = Color(0xFFFFFFFF);
  static const surfaceMuted = Color(0xFFF0F4F1);
  static const hairline = Color(0xFFE3EAE6);
  static const ink = Color(0xFF0E1F17);
  static const inkSoft = Color(0xFF4E635A);
  static const inkMuted = Color(0xFF86988F);
  static const brand = Color(0xFF0E8F55);
  static const brandDeep = Color(0xFF0A7A48);
  static const brandBright = Color(0xFF2FBF7B);
  static const brandWash = Color(0xFFE7F6EC);

  // ───────────────────── Сообщения ───────────────────────────────
  /// Исходящий пузырь — мягкая зелень.
  static const bubbleSent = Color(0xFFDCF3E3);

  /// Входящий пузырь — белый.
  static const bubbleReceived = Color(0xFFFFFFFF);

  /// Отметка «прочитано».
  static const readTick = Color(0xFF2FBF7B);

  static const inputBorder = Color(0xFF0E8F55);
  static const pattern = Color(0x0D0E8F55);

  // ───────── Токены прошлых версий (оставлены для совместимости) ──
  static const glass = Color(0xFFFFFFFF);
  static const glassStrong = Color(0xFFFFFFFF);
  static const glassSoft = Color(0xFFF0F4F1);
  static const glassFaint = Color(0x00FFFFFF);
  static const glassBorder = Color(0xFFE3EAE6);
  static const glassBorderSoft = Color(0xFFE3EAE6);
  static const glassShadow = Color(0x0F0E1F17);

  static const onAccent = Colors.white;
  static const onGlass = darkGreen;

  // ───────────────────────── Градиенты ───────────────────────────
  /// Фон приложения: почти незаметный переход сверху вниз.
  static const aurora = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFF7FAF8), Color(0xFFF1F6F3)],
  );

  /// Фон чата.
  static const chatAurora = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFF6FAF7), Color(0xFFF0F6F2)],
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

  /// Акцентная кнопка: два близких тона дают мягкий объём.
  static const accentGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF149A5C), Color(0xFF0C8550)],
  );

  static const accentHairline = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x00FFFFFF), Color(0x00FFFFFF)],
  );

  static const bubbleSentGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFE1F6E8), Color(0xFFD7F1E0)],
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
    colors: [Color(0xFF1AA766), Color(0xFF0A7A48)],
  );

  static const coinGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFD9A63A), Color(0xFFC08A1B)],
  );

  static const dangerGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFE15B5B), Color(0xFFC93F3F)],
  );

  // ───────────────────────── Тени ────────────────────────────────
  /// Тень уровня «поле/чип».
  static const shadowSoft = <BoxShadow>[
    BoxShadow(color: Color(0x0A0E1F17), blurRadius: 2, offset: Offset(0, 1)),
  ];

  /// Тень карточки.
  static const shadowCard = <BoxShadow>[
    BoxShadow(color: Color(0x080E1F17), blurRadius: 3, offset: Offset(0, 1)),
    BoxShadow(color: Color(0x0A0E1F17), blurRadius: 16, offset: Offset(0, 6)),
  ];

  static const shadowAccent = <BoxShadow>[
    BoxShadow(color: Color(0x2A0E8F55), blurRadius: 18, offset: Offset(0, 6)),
  ];

  /// Тень «парящей» панели (нижняя навигация, панель ввода).
  static const shadowFloating = <BoxShadow>[
    BoxShadow(color: Color(0x0D0E1F17), blurRadius: 4, offset: Offset(0, 1)),
    BoxShadow(color: Color(0x140E1F17), blurRadius: 24, offset: Offset(0, 10)),
  ];
}
