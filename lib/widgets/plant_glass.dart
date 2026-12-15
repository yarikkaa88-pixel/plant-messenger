import 'package:flutter/material.dart';

import '../theme/plant_colors.dart';
import '../theme/plant_motion.dart';
import '../theme/plant_typography.dart';

/// Поверхность PLANT: карточка, панель, плашка.
///
/// Слои вместо «стекла»: белая заливка, тонкая граница и мягкая тень.
/// Параметр [blur] оставлен для совместимости и не используется.
class PlantGlass extends StatelessWidget {
  const PlantGlass({
    super.key,
    required this.child,
    this.radius = 18,
    this.blur = 0,
    this.padding,
    this.margin,
    this.color,
    this.gradient,
    this.borderColor = PlantColors.hairline,
    this.borderWidth = 1,
    this.shadows = const [],
    this.width,
    this.height,
    this.alignment,
  });

  final Widget child;
  final double radius;
  final double blur;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? color;
  final Gradient? gradient;
  final Color borderColor;
  final double borderWidth;
  final List<BoxShadow> shadows;
  final double? width;
  final double? height;
  final AlignmentGeometry? alignment;

  @override
  Widget build(BuildContext context) {
    final flat = gradient != null && gradient!.colors.length == 1;
    final surface = Container(
      width: width,
      height: height,
      alignment: alignment,
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null
            ? (color ?? PlantColors.surface)
            : (flat ? gradient!.colors.first : null),
        gradient: flat ? null : gradient,
        borderRadius: BorderRadius.circular(radius),
        border: borderWidth > 0
            ? Border.all(color: borderColor, width: borderWidth)
            : null,
        boxShadow: shadows,
      ),
      child: child,
    );

    if (margin == null) return surface;
    return Padding(padding: margin!, child: surface);
  }
}

/// Подложка шапки: фон приложения и тонкая линия снизу.
class PlantGlassBar extends StatelessWidget {
  const PlantGlassBar({
    super.key,
    this.tint = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [PlantColors.chatBg, PlantColors.chatBg],
    ),
    this.blur = 0,
    this.borderColor = PlantColors.hairline,
    this.shadowColor = const Color(0x00000000),
  });

  final Gradient tint;
  final double blur;
  final Color borderColor;
  final Color shadowColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: tint.colors.first,
        border: Border(bottom: BorderSide(color: borderColor, width: 1)),
      ),
    );
  }
}

/// Круглая иконка-кнопка.
///
/// [solid] даёт заливку бренда, [soft] — мягкую зелёную плашку.
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    this.onPressed,
    this.tooltip,
    this.color = PlantColors.inkSoft,
    this.size = 40,
    this.iconSize = 20,
    this.gradient,
    this.solid = false,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color color;
  final double size;
  final double iconSize;
  final Gradient? gradient;
  final bool solid;

  @override
  Widget build(BuildContext context) {
    final background = solid
        ? (gradient?.colors.first ?? PlantColors.brand)
        : PlantColors.surfaceMuted;

    final button = PressableScale(
      onTap: onPressed,
      scale: 0.92,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: background,
        ),
        child: Icon(
          icon,
          size: iconSize,
          color: solid ? Colors.white : color,
        ),
      ),
    );

    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}

/// Панель нижней навигации.
///
/// Выбранный пункт получает мягкую плашку-«пилюлю», иконка и подпись
/// меняют цвет плавно, без рывков.
class PlantNavBar extends StatelessWidget {
  const PlantNavBar({
    super.key,
    required this.index,
    required this.onChanged,
    required this.items,
  });

  final int index;
  final ValueChanged<int> onChanged;
  final List<PlantNavItem> items;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Container(
      decoration: const BoxDecoration(
        color: PlantColors.surface,
        border: Border(
          top: BorderSide(color: PlantColors.hairline, width: 1),
        ),
        boxShadow: PlantColors.shadowFloating,
      ),
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SizedBox(
        height: 64,
        child: Row(
          children: [
            for (var i = 0; i < items.length; i++)
              Expanded(
                child: _NavButton(
                  item: items[i],
                  selected: i == index,
                  onTap: () => onChanged(i),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Описание пункта навигации.
class PlantNavItem {
  const PlantNavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final PlantNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween<double>(end: selected ? 1 : 0),
            duration: PlantMotion.base,
            curve: PlantMotion.curve,
            builder: (context, t, _) => Container(
              padding: EdgeInsets.symmetric(
                horizontal: 14 * t + 10,
                vertical: 4,
              ),
              decoration: BoxDecoration(
                color: Color.lerp(
                  Colors.transparent,
                  PlantColors.brandWash,
                  t,
                ),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                selected ? item.selectedIcon : item.icon,
                size: 22,
                color: Color.lerp(PlantColors.inkMuted, PlantColors.brand, t),
              ),
            ),
          ),
          const SizedBox(height: 2),
          AnimatedDefaultTextStyle(
            duration: PlantMotion.base,
            curve: PlantMotion.curve,
            style: PlantText.nav(selected: selected),
            child: Text(item.label, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
  }
}

/// Ручка-«грабер» для шторок.
class GlassSheetHandle extends StatelessWidget {
  const GlassSheetHandle({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 4,
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: PlantColors.hairline,
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }
}

/// Нижняя шторка.
Future<T?> showPlantSheet<T>(
  BuildContext context, {
  required Widget child,
  bool isScrollControlled = false,
  EdgeInsetsGeometry? padding,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x5C0E1F17),
    builder: (sheetContext) => Container(
      decoration: const BoxDecoration(
        color: PlantColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: padding ??
          EdgeInsets.only(
            top: 12,
            bottom: 14 + MediaQuery.paddingOf(sheetContext).bottom,
          ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const GlassSheetHandle(),
          child,
        ],
      ),
    ),
  );
}

/// Пункт шторки.
class PlantSheetAction extends StatelessWidget {
  const PlantSheetAction({
    super.key,
    required this.icon,
    required this.label,
    this.subtitle,
    this.onTap,
    this.color = PlantColors.ink,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
  final VoidCallback? onTap;
  final Color color;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final effective = danger ? PlantColors.danger : color;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: danger
                        ? PlantColors.danger.withValues(alpha: 0.1)
                        : PlantColors.brandWash,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    icon,
                    size: 20,
                    color: danger ? PlantColors.danger : PlantColors.brandDeep,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: PlantText.title(size: 15.5, color: effective),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 1),
                        Text(subtitle!, style: PlantText.caption(size: 12.5)),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
