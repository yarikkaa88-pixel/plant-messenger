import 'package:flutter/material.dart';

import '../models/plant_channel.dart';
import '../models/plant_user.dart';
import '../theme/plant_colors.dart';
import '../theme/plant_typography.dart';

/// Аватар в стиле Telegram.
///
/// Плоский цветной круг (без градиента и свечения), инициал или
/// иконка-заглушка и индикатор «в сети».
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

  /// Аватар канала (иконка вещания + аплоад).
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
  static PlantAvatar forGroup(String? name, ImageProvider? image,
      {double radius = 26}) {
    return PlantAvatar(
      image: image,
      label: name,
      icon: Icons.groups_rounded,
      radius: radius,
    );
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
    final fallback = icon != null
        ? Icon(icon, size: radius * 1.05, color: Colors.white)
        : Text(
            _initial ?? '🌿',
            style: PlantText.button(size: radius * 0.9),
          );

    final core = ClipOval(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: image == null ? PlantColors.header : PlantColors.limeLight,
        ),
        child: image == null
            ? fallback
            : Image(
                image: image!,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => fallback,
              ),
      ),
    );

    final content = core;

    if (!online) return content;

    return SizedBox(
      width: size + 6,
      height: size + 6,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(left: 0, top: 0, child: content),
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: radius * 0.55,
              height: radius * 0.55,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: PlantColors.accent,
                border: Border.all(color: PlantColors.lime, width: 2),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
