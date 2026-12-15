import 'package:flutter/material.dart';

import '../theme/plant_colors.dart';
import '../theme/plant_typography.dart';
import 'plant_glass.dart';

/// Вид кнопки.
enum PlantButtonVariant {
  /// Основное действие — зелёный градиент.
  primary,

  /// Второстепенное — стекло.
  glass,

  /// Текстовое действие без подложки.
  ghost,
}

/// Кнопка PLANT в стиле Telegram: плоская, скруглённая, без капса.
class PlantButton extends StatefulWidget {
  const PlantButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = PlantButtonVariant.primary,
    this.loading = false,
    this.height = 56,
  });

  final String label;
  final VoidCallback onPressed;
  final IconData? icon;
  final PlantButtonVariant variant;
  final bool loading;
  final double height;

  @override
  State<PlantButton> createState() => _PlantButtonState();
}

class _PlantButtonState extends State<PlantButton> {
  bool _pressed = false;

  bool get _enabled => !widget.loading;

  @override
  Widget build(BuildContext context) {
    final isPrimary = widget.variant == PlantButtonVariant.primary;
    final isGlass = widget.variant == PlantButtonVariant.glass;
    final foreground = isPrimary ? PlantColors.onAccent : PlantColors.darkGreen;

    final button = Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(widget.height / 2),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _enabled ? widget.onPressed : null,
        onTapDown: _enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: _enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: _enabled ? () => setState(() => _pressed = false) : null,
        child: Ink(
          height: widget.height,
          decoration: BoxDecoration(
            color: isPrimary
                ? PlantColors.accent
                : (isGlass ? PlantColors.limeLight : Colors.transparent),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Center(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.loading)
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: foreground,
                    ),
                  )
                else if (widget.icon != null)
                  Icon(widget.icon, size: 20, color: foreground),
                if (widget.loading || widget.icon != null)
                  const SizedBox(width: 10),
                Text(
                  widget.loading ? '${widget.label}...' : widget.label,
                  style: PlantText.button(color: foreground),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return AnimatedScale(
      scale: _pressed ? 0.985 : 1,
      duration: const Duration(milliseconds: 100),
      curve: Curves.easeOut,
      child: SizedBox(width: double.infinity, child: button),
    );
  }
}

/// Компактная «пилюля»-кнопка для действий в списках.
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
    return Material(
      color: filled ? PlantColors.accent : PlantColors.limeLight,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 17,
                  color: filled ? Colors.white : PlantColors.accentDeep,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: PlantText.button(
                  size: 14,
                  color: filled ? Colors.white : PlantColors.accentDeep,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


