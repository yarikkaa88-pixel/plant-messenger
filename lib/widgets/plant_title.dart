import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/plant_colors.dart';
import '../theme/plant_typography.dart';

/// Знак PLANT: скруглённый квадрат с ростком.
class PlantLogo extends StatelessWidget {
  const PlantLogo({super.key, this.size = 92});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: PlantColors.brandGradient,
        borderRadius: BorderRadius.circular(size * 0.32),
        boxShadow: PlantColors.shadowAccent,
      ),
      child: Icon(Icons.spa_rounded, size: size * 0.44, color: Colors.white),
    );
  }
}

/// Надпись-логотип.
class PlantTitle extends StatelessWidget {
  const PlantTitle({super.key, this.fontSize = 34});

  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Text(
      'PLANT',
      style: PlantText.display(
        size: fontSize,
        color: PlantColors.ink,
        weight: FontWeight.w800,
        letterSpacing: 3,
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
          color: PlantColors.inkSoft,
          height: 1.45,
        ),
      ),
    );
  }
}

/// Компактный заголовок раздела на плашке.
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
        color: PlantColors.brandWash,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: PlantColors.brandDeep),
          const SizedBox(width: 7),
          Text(
            label,
            style: PlantText.micro(size: 12, color: PlantColors.brandDeep),
          ),
        ],
      ),
    );
  }
}

/// Крупный заголовок раздела.
TextStyle plantSectionTitleStyle({double size = 18}) => GoogleFonts.nunito(
      fontSize: size,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.2,
      color: PlantColors.ink,
    );
