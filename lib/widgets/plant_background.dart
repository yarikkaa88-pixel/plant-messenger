import 'package:flutter/material.dart';

import '../theme/plant_colors.dart';

/// Фон приложения.
///
/// Ровный светлый слой и почти невидимый «обойный» узор: он даёт фактуру,
/// но не спорит с содержимым.
class PlantBackground extends StatelessWidget {
  const PlantBackground({
    super.key,
    required this.child,
    this.pattern = true,
    this.blobs = false,
    this.gradient = PlantColors.aurora,
  });

  final Widget child;
  final bool pattern;
  final bool blobs;
  final Gradient gradient;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(gradient: gradient),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (pattern)
            const Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _PlantPatternPainter()),
              ),
            ),
          child,
        ],
      ),
    );
  }
}

/// Узор из тонких линий: шаг крупный, контраст низкий.
class _PlantPatternPainter extends CustomPainter {
  const _PlantPatternPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = PlantColors.brand.withValues(alpha: 0.035)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round;

    const spacing = 118.0;
    for (var y = -spacing; y < size.height + spacing; y += spacing) {
      final rowShift = ((y / spacing).round() % 2) * spacing / 2;
      for (var x = -spacing; x < size.width + spacing; x += spacing) {
        _drawLeaf(canvas, Offset(x + rowShift, y), 9, stroke);
      }
    }
  }

  void _drawLeaf(Canvas canvas, Offset center, double half, Paint paint) {
    canvas.drawLine(
      center - Offset(half, half),
      center + Offset(half, half),
      paint,
    );
    canvas.drawLine(
      center - Offset(-half, half),
      center + Offset(half, -half),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
