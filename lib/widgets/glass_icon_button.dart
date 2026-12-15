import 'package:flutter/material.dart';

import '../theme/plant_colors.dart';

/// Круглая иконка-кнопка в стиле Telegram.
///
/// Прозрачная по умолчанию (иконка серая), либо [solid] — сплошная
/// зелёная заливка. Используется в шапках, шторках и панелях.
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    this.size = 48,
    this.iconSize = 22,
    this.color,
    this.gradient,
    this.solid = false,
    this.onPressed,
  });

  final IconData icon;
  final double size;
  final double iconSize;
  final Color? color;
  final Gradient? gradient;
  final bool solid;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final iconColor = color ?? PlantColors.darkGreen;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(size / 2),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(size / 2),
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: solid
                ? PlantColors.accent
                : (gradient == null ? null : gradient!.colors.first),
          ),
          child: Icon(icon, size: iconSize, color: iconColor),
        ),
      ),
    );
  }
}
