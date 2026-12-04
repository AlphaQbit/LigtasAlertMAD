import 'package:flutter/material.dart';

import '../tokens.dart';

/// A mobile-sized adaptation of WEB's red/navy striped side gutters.
class HazardBorder extends StatelessWidget {
  const HazardBorder({super.key});

  @override
  Widget build(BuildContext context) => const IgnorePointer(
        child: ExcludeSemantics(
          child: SizedBox(
              height: 4,
              width: double.infinity,
              child: CustomPaint(painter: _HazardPainter())),
        ),
      );
}

class _HazardPainter extends CustomPainter {
  const _HazardPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawColor(LigtasColors.inkLight, BlendMode.srcOver);
    final paint = Paint()..color = LigtasColors.primary;
    for (double x = -size.height; x < size.width + size.height; x += 16) {
      canvas.drawPath(
          Path()
            ..moveTo(x, 0)
            ..lineTo(x + 8, 0)
            ..lineTo(x + 8 - size.height, size.height)
            ..lineTo(x - size.height, size.height)
            ..close(),
          paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HazardPainter oldDelegate) => false;
}
