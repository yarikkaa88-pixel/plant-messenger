import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/plant_colors.dart';
import '../theme/plant_typography.dart';

/// Универсальная плоская поверхность (карточка/панель) в стиле Telegram.
///
/// Сохраняет имя и параметры старого «стекла», но больше не размывает
/// фон — это белый прямоугольник с тонкой границей и скруглением.
/// Параметр [blur] оставлен для совместимости и игнорируется.
class PlantGlass extends StatelessWidget {
  const PlantGlass({
    super.key,
    required this.child,
    this.radius = 12,
    this.blur = 0,
    this.padding,
    this.margin,
    this.color,
    this.gradient,
    this.borderColor = PlantColors.divider,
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
    final borderRadius = BorderRadius.circular(radius);
    final flat = gradient != null && gradient!.colors.length == 1;
    final surface = Container(
      width: width,
      height: height,
      alignment: alignment,
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null
            ? (color ?? PlantColors.glass)
            : (flat ? gradient!.colors.first : null),
        // Плоские градиенты сводим к сплошному цвету — как в Telegram.
        gradient: flat ? null : gradient,
        borderRadius: borderRadius,
        border: Border.all(color: borderColor, width: borderWidth),
        boxShadow: shadows,
      ),
      child: child,
    );

    Widget result = surface;
    if (margin != null) {
      result = Padding(padding: margin!, child: result);
    }
    return result;
  }
}

/// Подложка шапки в стиле Telegram.
///
/// Ставится в `AppBar.flexibleSpace` — сплошной белый фон
/// с тонким разделителем снизу (без размытия).
class PlantGlassBar extends StatelessWidget {
  const PlantGlassBar({
    super.key,
    this.tint = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [PlantColors.lime, PlantColors.lime],
    ),
    this.blur = 0,
    this.borderColor = PlantColors.divider,
    this.shadowColor = const Color(0x00000),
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

/// Круглая иконка-кнопка в стиле Telegram.
///
/// По умолчанию — прозрачная, с серой иконкой; [solid] даёт
/// сплошную зелёную заливку (например, кнопка «написать»).
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    this.onPressed,
    this.tooltip,
    this.color = PlantColors.muted,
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
    final button = Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: solid
                ? (gradient == null ? PlantColors.accent : gradient!.colors.first)
                : (gradient == null ? null : gradient!.colors.first),
          ),
          child: Icon(icon, size: iconSize, color: color),
        ),
      ),
    );

    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}

/// Панель нижней навигации в стиле Telegram.
///
/// Плоская белая полоса во всю ширину с тонким разделителем сверху,
/// иконки и подписи, активный пункт — зелёный.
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
        color: PlantColors.lime,
        border: Border(
          top: BorderSide(color: PlantColors.divider, width: 1),
        ),
      ),
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SizedBox(
        height: 54,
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
    final tint = selected ? PlantColors.accent : PlantColors.muted;
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            selected ? item.selectedIcon : item.icon,
            size: 24,
            color: tint,
          ),
          const SizedBox(height: 2),
          Text(
            item.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: PlantText.nav(selected: selected),
          ),
        ],
      ),
    );
  }
}

/// Ручка-«грабер» для стеклянных шторок.
class GlassSheetHandle extends StatelessWidget {
  const GlassSheetHandle({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 4.5,
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: PlantColors.muted.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }
}

/// Нижняя шторка в стиле Telegram.
///
/// Белая панель со скруглением сверху и ручкой-грабером.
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
    barrierColor: Colors.black.withValues(alpha: 0.32),
    builder: (sheetContext) => Container(
      decoration: const BoxDecoration(
        color: PlantColors.lime,
        borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
      ),
      padding: padding ??
          EdgeInsets.only(
            top: 10,
            bottom: 12 + MediaQuery.paddingOf(sheetContext).bottom,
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

/// Пункт шторки (строка списка).
class PlantSheetAction extends StatelessWidget {
  const PlantSheetAction({
    super.key,
    required this.icon,
    required this.label,
    this.subtitle,
    this.onTap,
    this.color = PlantColors.darkGreen,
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Icon(icon, size: 22, color: effective),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: PlantText.title(size: 16, color: effective),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(subtitle!, style: PlantText.caption(size: 13)),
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


