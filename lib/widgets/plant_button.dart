import 'package:flutter/material.dart';

import '../theme/plant_colors.dart';
import '../theme/plant_motion.dart';
import '../theme/plant_typography.dart';

/// Вид кнопки.
enum PlantButtonVariant {
  /// Основное действие.
  primary,

  /// Второстепенное: мягкая плашка.
  glass,

  /// Текстовое действие без подложки.
  ghost,
}

/// Основная кнопка PLANT.
///
/// Пилюля с лёгким градиентом и тенью; при нажатии слегка ужимается,
/// чтобы нажатие чувствовалось.
class PlantButton extends StatelessWidget {
  const PlantButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = PlantButtonVariant.primary,
    this.loading = false,
    this.height = 54,
  });

  final String label;
  final VoidCallback onPressed;
  final IconData? icon;
  final PlantButtonVariant variant;
  final bool loading;
  final double height;

  @override
  Widget build(BuildContext context) {
    final isPrimary = variant == PlantButtonVariant.primary;
    final isGlass = variant == PlantButtonVariant.glass;
    final foreground = isPrimary
        ? Colors.white
        : (isGlass ? PlantColors.ink : PlantColors.brand);
    final radius = BorderRadius.circular(height / 2);

    final content = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading)
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: foreground,
            ),
          )
        else if (icon != null)
          Icon(icon, size: 19, color: foreground),
        if (loading || icon != null) const SizedBox(width: 9),
        Text(
          loading ? '$label…' : label,
          style: PlantText.button(size: 15.5, color: foreground),
        ),
      ],
    );

    return PressableScale(
      onTap: loading ? null : onPressed,
      scale: 0.98,
      child: Container(
        height: height,
        width: double.infinity,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: isPrimary ? PlantColors.accentGradient : null,
          color: isPrimary
              ? null
              : (isGlass ? PlantColors.surfaceMuted : Colors.transparent),
          borderRadius: radius,
          boxShadow: isPrimary ? PlantColors.shadowAccent : null,
        ),
        child: content,
      ),
    );
  }
}

/// Компактная «пилюля» для действий в списках.
class PlantPillButton extends StatelessWidget {
  const PlantPillButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.filled = true,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: onPressed,
      scale: 0.95,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: filled ? PlantColors.brand : PlantColors.surfaceMuted,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 16,
                color: filled ? Colors.white : PlantColors.brandDeep,
              ),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: PlantText.button(
                size: 13.5,
                color: filled ? Colors.white : PlantColors.brandDeep,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
