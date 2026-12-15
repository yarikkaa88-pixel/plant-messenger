import 'package:flutter/material.dart';

import '../theme/plant_colors.dart';

/// Фон приложения в стиле Telegram.
///
/// Сплошная светлая подложка и (опционально) деликатный
/// «обойный» узор — как фон чата в Telegram.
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
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: gradient.colors.first),
        if (pattern) const Positioned.fill(child: _PatternLayer()),
        child,
      ],
    );
  }
}

class _PatternLayer extends StatelessWidget {
  const _PatternLayer();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(painter: _PlantPatternPainter()),
    );
  }
}

/// Деликатный «обойный» узор в духе фона чата Telegram.
class _PlantPatternPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = PlantColors.accent.withValues(alpha: 0.055)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;

    final dot = Paint()
      ..color = PlantColors.accent.withValues(alpha: 0.07)
      ..style = PaintingStyle.fill;

    const spacing = 96.0;
    for (var y = -spacing; y < size.height + spacing; y += spacing) {
      final rowShift = ((y / spacing).round() % 2) * spacing / 2;
      for (var x = -spacing; x < size.width + spacing; x += spacing) {
        final offset = Offset(x + rowShift, y);
        _drawLeaf(canvas, offset, 10, paint);
        canvas.drawCircle(offset + const Offset(30, 40), 2, dot);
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

