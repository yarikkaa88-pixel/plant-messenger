import 'package:flutter/material.dart';

/// Палитра PLANT в стиле Telegram.
///
/// Плоские поверхности, зелёный акцент в духе Telegram, разделители-
/// хэйрлайны и пузыри сообщений как в мессенджере.
/// Базовые имена сохранены (lime, header, darkGreen, ...), поэтому
/// существующий код продолжает работать без правок.
abstract final class PlantColors {
  // ───────────────────────── Фоны ────────────────────────────────
  static const lime = Color(0xFFFFFFFF);
  static const limeLight = Color(0xFFF4F4F5);
  static const chatBg = Color(0xFFF7F8F7);
  static const listTile = Color(0xFFEBF6EE);

  // ───────────────────────── Текст ───────────────────────────────
  static const darkGreen = Color(0xFF0F0F0F);
  static const forest = Color(0xFF4A4A4A);
  static const muted = Color(0xFF8D8D93);

  /// Разделитель-хэйрлайн (как в списках Telegram).
  static const divider = Color(0xFFE4E6E5);

  // ───────────────────────── Акценты ─────────────────────────────
  static const button = Color(0xFF3F9E56);
  static const header = Color(0xFF4FAE5C);
  static const accent = Color(0xFF4FAE5C);
  static const accentDeep = Color(0xFF3F9E56);
  static const accentSoft = Color(0xFFC7E8CE);
  static const mint = Color(0xFF7FD48C);
  static const teal = Color(0xFF4FAE5C);
  static const gold = Color(0xFFE7A93F);
  static const danger = Color(0xFFE53935);

  /// Фон «выбранного» пункта/строки (мягкая зелень).
  static const selected = Color(0xFFE6F3E9);

  // ───────────────────── Сообщения (Telegram) ────────────────────
  /// Исходящий пузырь — светло-зелёный, как в Telegram.
  static const bubbleSent = Color(0xFFEFFDDE);

  /// Входящий пузырь — белый.
  static const bubbleReceived = Color(0xFFFFFFFF);

  /// Зелёная «галочка прочитано».
  static const readTick = Color(0xFF4FAE5C);

  static const inputBorder = Color(0xFF4FAE5C);
  static const pattern = Color(0x140A3B24);

  // ───────── Токены, оставшиеся от Apple Glass (теперь плоские) ───
  // Имена сохранены для совместимости, значения — без прозрачности.
  static const glass = Color(0xFFFFFFFF);
  static const glassStrong = Color(0xFFFFFFFF);
  static const glassSoft = Color(0xFFF4F4F5);
  static const glassFaint = Color(0x00FFFFFF);

  /// Тень стекла (архив).
  static const glassBorder = Color(0xFFE4E6E5);
  static const glassBorderSoft = Color(0xFFE4E6E5);
  static const glassShadow = Color(0x14000000);

  static const onAccent = Colors.white;
  static const onGlass = darkGreen;

  // ───────────── Градиенты → плоские заливки (Telegram) ──────────
  /// Фон приложения.
  static const aurora = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [chatBg, chatBg],
  );

  /// Фон чатов и каналов.
  static const chatAurora = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [chatBg, chatBg],
  );

  /// Карточки и панели.
  static const cardGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [lime, lime],
  );

  /// Шторки и модальные окна.
  static const sheetGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [lime, lime],
  );

  /// Акцентная кнопка.
  static const accentGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [accent, accent],
  );

  /// Верхний блик — отключён.
  static const accentHairline = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x00FFFFFF), Color(0x00FFFFFF)],
  );

  /// Исходящее сообщение.
  static const bubbleSentGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [bubbleSent, bubbleSent],
  );

  /// Входящее сообщение.
  static const bubbleReceivedGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [bubbleReceived, bubbleReceived],
  );

  /// Брендовый акцент (логотип, аватар).
  static const brandGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [header, header],
  );

  /// Монеты.
  static const coinGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [gold, gold],
  );

  /// Ошибки.
  static const dangerGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [danger, danger],
  );

  // ───────────────────────── Тени ────────────────────────────────
  /// Telegram почти не использует тени — оставляем едва заметные.
  static const shadowSoft = <BoxShadow>[];

  static const shadowCard = <BoxShadow>[];

  /// Акцентная кнопка — без свечения.
  static const shadowAccent = <BoxShadow>[];

  /// Тень «парящей» панели.
  static const shadowFloating = <BoxShadow>[
    BoxShadow(color: Color(0x14000000), blurRadius: 12, offset: Offset(0, 4)),
  ];
}
