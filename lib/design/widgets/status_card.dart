import 'package:flutter/material.dart';

import '../tokens.dart';

/// A card with a colored left accent bar, matching the WEB alert-card and
/// the contacts guideline-card tone bars.
///
/// Used for status panels, details panels, and progress steps.
class LigtasStatusCard extends StatelessWidget {
  const LigtasStatusCard({
    super.key,
    required this.child,
    this.accent = LigtasColors.primary,
    this.padding = const EdgeInsets.all(18),
    this.radius = 20,
    this.border,
    this.dark,
  });

  /// Card content.
  final Widget child;

  /// Left accent bar color. Defaults to the primary red.
  final Color accent;

  /// Inner padding. Defaults to 18, matching the WEB cards.
  final EdgeInsetsGeometry padding;

  /// Corner radius. Defaults to 20.
  final double radius;

  /// Optional border override. Defaults to the token border.
  final Border? border;

  final bool? dark;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = this.dark ?? theme.brightness == Brightness.dark;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: this.dark == null
            ? (theme.cardTheme.color ?? scheme.surface)
            : (dark ? LigtasColors.darkSurface : LigtasColors.surface),
        border:
            border ??
            Border.all(
              color: this.dark == null
                  ? scheme.outlineVariant
                  : (dark ? LigtasColors.darkBorder : LigtasColors.border),
            ),
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.35 : 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      // The bar is positioned behind the content and stretches between the
      // stack's top and bottom, so it always matches the content's real
      // rendered height. IntrinsicHeight would underestimate some children
      // (e.g. ListTile) and force them to overflow.
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            child: Container(
              width: 5,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: const BorderRadius.all(Radius.circular(3)),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 19),
            child: SizedBox(width: double.infinity, child: child),
          ),
        ],
      ),
    );
  }
}
