import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/plant_colors.dart';
import '../theme/plant_typography.dart';

/// Логотип-бейдж PLANT: плоский зелёный круг.
class PlantLogo extends StatelessWidget {
  const PlantLogo({super.key, this.size = 92});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: PlantColors.accent,
      ),
      child: Icon(Icons.spa_rounded, size: size * 0.46, color: Colors.white),
    );
  }
}

/// Логотип-надпись PLANT (плоский зелёный).
class PlantTitle extends StatelessWidget {
  const PlantTitle({super.key, this.fontSize = 34});

  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Text(
      'PLANT',
      style: PlantText.display(
        size: fontSize,
        color: PlantColors.accent,
        weight: FontWeight.w800,
        letterSpacing: 1.2,
      ),
    );
  }
}

/// Подзаголовок под логотипом.
class PlantSubtitle extends StatelessWidget {
  const PlantSubtitle({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: PlantText.body(
          size: 15,
          color: PlantColors.muted,
          weight: FontWeight.w400,
          height: 1.4,
        ),
      ),
    );
  }
}

/// Заголовок раздела на подложке-«пилюле».
class PlantSectionPill extends StatelessWidget {
  const PlantSectionPill({
    super.key,
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: PlantColors.limeLight,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: PlantColors.accentDeep),
          const SizedBox(width: 7),
          Text(label, style: PlantText.caption(size: 13)),
        ],
      ),
    );
  }
}

/// Крупный заголовок раздела (шапки списков, шторок).
TextStyle plantSectionTitleStyle({double size = 18}) => GoogleFonts.nunito(
      fontSize: size,
      fontWeight: FontWeight.w700,
      letterSpacing: 0,
      color: PlantColors.darkGreen,
    );

