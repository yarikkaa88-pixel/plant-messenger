import 'package:flutter/material.dart';

import '../models/plant_channel.dart';
import '../models/plant_user.dart';
import '../theme/plant_colors.dart';
import '../theme/plant_typography.dart';

/// Аватар PLANT.
///
/// Если картинки нет — детерминированный зелёный градиент и инициал:
/// у одного и того же человека цвет не меняется между запусками.
class PlantAvatar extends StatelessWidget {
  const PlantAvatar({
    super.key,
    this.image,
    this.radius = 26,
    this.icon,
    this.label,
    this.online = false,
    this.ring = true,
  });

  /// Аватар пользователя (ник + аплоад).
  static PlantAvatar forUser(PlantUser? user, {double radius = 26}) {
    final path = user?.avatarPath;
    final hasCustom = path != null && path.isNotEmpty;
    return PlantAvatar(
      image: hasCustom ? user!.avatarProvider() : null,
      label: user?.nickname,
      icon: Icons.person_rounded,
      online: user?.online ?? false,
      radius: radius,
    );
  }

  /// Аватар канала.
  static PlantAvatar forChannel(PlantChannel? channel, {double radius = 26}) {
    final path = channel?.avatarPath;
    final hasCustom = path != null && path.isNotEmpty;
    return PlantAvatar(
      image: hasCustom ? channel!.avatarProvider() : null,
      label: channel?.name,
      icon: Icons.campaign_rounded,
      radius: radius,
    );
  }

  /// Аватар группового чата.
  static PlantAvatar forGroup(
    String? name,
    ImageProvider? image, {
    double radius = 26,
  }) {
    return PlantAvatar(
      image: image,
      label: name,
      icon: Icons.groups_rounded,
      radius: radius,
    );
  }

  static const _palettes = <List<Color>>[
    [Color(0xFF1FA96A), Color(0xFF0A7A48)],
    [Color(0xFF33B183), Color(0xFF127E5B)],
    [Color(0xFF2C9E8C), Color(0xFF116B60)],
    [Color(0xFF56AE6A), Color(0xFF237A3F)],
    [Color(0xFF23976E), Color(0xFF0D6647)],
  ];

  List<Color> get _palette {
    final text = label ?? '';
    var hash = 0;
    for (final unit in text.codeUnits) {
      hash = (hash * 31 + unit) & 0x7FFFFFFF;
    }
    return _palettes[hash % _palettes.length];
  }

  final ImageProvider? image;
  final double radius;
  final IconData? icon;
  final String? label;
  final bool online;
  final bool ring;

  String? get _initial {
    final text = label?.trim();
    if (text == null || text.isEmpty) return null;
    return text.substring(0, 1).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final size = radius * 2;
    final colors = _palette;

    final fallback = icon != null && _initial == null
        ? Icon(icon, size: radius * 0.95, color: Colors.white)
        : Text(
            _initial ?? '🌿',
            style: PlantText.button(size: radius * 0.85),
          );

    final core = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: image == null
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: colors,
              )
            : null,
        color: image == null ? null : PlantColors.surfaceMuted,
      ),
      clipBehavior: Clip.antiAlias,
      child: image == null
          ? fallback
          : Image(
              image: image!,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => fallback,
            ),
    );

    if (!online) return core;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          core,
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: radius * 0.52,
              height: radius * 0.52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: PlantColors.brandBright,
                border: Border.all(color: PlantColors.chatBg, width: 2),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
