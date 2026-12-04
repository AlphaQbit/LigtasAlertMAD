import 'package:flutter/material.dart';

/// Static, clipped WEB-inspired radar rings, excluded from touch and semantics.
class RadarDecoration extends StatelessWidget {
  const RadarDecoration({super.key});

  @override
  Widget build(BuildContext context) => const IgnorePointer(
        child: ExcludeSemantics(
          child: ClipRect(child: CustomPaint(painter: _RadarPainter())),
        ),
      );
}

class _RadarPainter extends CustomPainter {
  const _RadarPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width - 20, 0);
    final paint = Paint()
      ..color = const Color(0x24FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final radius in [56.0, 108.0, 160.0]) {
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(_RadarPainter oldDelegate) => false;
}
