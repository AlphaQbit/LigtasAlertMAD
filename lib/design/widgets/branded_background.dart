import 'package:flutter/material.dart';

import '../tokens.dart';

/// Branded theme canvas; only the viewport is painted, never scroll extent.
class BrandedBackground extends StatelessWidget {
  const BrandedBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Positioned.fill(
        child: IgnorePointer(
          child: ExcludeSemantics(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _BackgroundPainter(
                  Theme.of(context).brightness == Brightness.dark,
                ),
              ),
            ),
          ),
        ),
      ),
      child,
    ],
  );
}

class _BackgroundPainter extends CustomPainter {
  const _BackgroundPainter(this.dark);

  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..color = dark ? LigtasColors.darkBackground : LigtasColors.background,
    );
    final dots = Paint()
      ..color = dark
          ? LigtasColors.darkDot
          : LigtasColors.textPrimary.withValues(alpha: .04);
    for (double y = 0; y < size.height; y += 22) {
      for (double x = 0; x < size.width; x += 22) {
        canvas.drawCircle(Offset(x, y), 1.2, dots);
      }
    }
    // CSS corner ellipses: 55%/60% wide, 45% tall, fading at 70%.
    for (final (center, width, color) in [
      (
        Offset(0, size.height),
        .55,
        dark
            ? LigtasColors.darkBlueGlow
            : LigtasColors.categorySecurity.withValues(alpha: .04),
      ),
      (
        Offset(size.width, 0),
        .6,
        dark
            ? LigtasColors.darkRedGlow
            : LigtasColors.primary.withValues(alpha: .06),
      ),
    ]) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.scale(size.width * width, size.height * .45);
      canvas.drawCircle(
        Offset.zero,
        1,
        Paint()
          ..shader = RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
            stops: const [0, .7],
          ).createShader(const Rect.fromLTRB(-1, -1, 1, 1)),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BackgroundPainter oldDelegate) =>
      oldDelegate.dark != dark;
}
