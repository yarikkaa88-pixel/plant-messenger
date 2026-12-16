import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/plant_colors.dart';
import '../theme/plant_typography.dart';

/// Знак PLANT: зелёная планета с кольцом на скруглённой плашке.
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
      child: SizedBox(
        width: size * 0.66,
        height: size * 0.66,
        child: CustomPaint(painter: PlanetMarkPainter()),
      ),
    );
  }
}

/// Рисует планету с кольцом: кольцо целиком уходит за шар, а его передняя
/// половина проступает поверх шара — так стык не виден.
class PlanetMarkPainter extends CustomPainter {
  const PlanetMarkPainter({this.sphere = const Color(0xFF6FCB43), this.ring = Colors.white});

  final Color sphere;
  final Color ring;

  static const double _tilt = -0.32;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width * 0.255;
    final ringRect = Rect.fromCenter(
      center: Offset.zero,
      width: size.width * 0.92,
      height: size.height * 0.30,
    );
    final strokeWidth = size.width * 0.072;

    final backRing = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = ring;
    final frontRing = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = ring;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(_tilt);
    canvas.drawOval(ringRect, backRing);
    canvas.restore();

    final sphereRect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.4, -0.45),
          radius: 1.15,
          colors: [Color.lerp(sphere, Colors.white, 0.42)!, sphere, Color.lerp(sphere, Colors.black, 0.18)!],
          stops: const [0, 0.62, 1],
        ).createShader(sphereRect),
    );

    // Передняя половина кольца видна только на фоне шара: снаружи кольцо
    // уже нарисовано, поэтому граница обрезки не заметна.
    canvas.save();
    canvas.clipPath(Path()..addOval(sphereRect));
    canvas.translate(center.dx, center.dy);
    canvas.rotate(_tilt);
    canvas.drawArc(ringRect, 0, math.pi, false, frontRing);
    canvas.restore();
  }

  @override
  bool shouldRepaint(PlanetMarkPainter oldDelegate) =>
      oldDelegate.sphere != sphere || oldDelegate.ring != ring;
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
