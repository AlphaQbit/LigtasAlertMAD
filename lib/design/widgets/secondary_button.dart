import 'package:flutter/material.dart';

import '../tokens.dart';
import '../typography.dart';

/// A secondary action button: surface background with a token border.
///
/// Mirrors the WEB `.btn` / `.btn-logout` / `#contactsTab .contacts-secondary-button`:
/// 1.5px border, 12-14px radius, same 54px height family as
/// [LigtasPrimaryButton].
class LigtasSecondaryButton extends StatelessWidget {
  const LigtasSecondaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.leading,
    this.foreground = LigtasColors.textPrimary,
    this.minHeight = 54,
    this.expand = false,
    this.radius = 12,
    this.dark,
  });

  /// Button label.
  final String label;

  /// Null disables the button.
  final VoidCallback? onPressed;

  /// Optional icon rendered before the label.
  final Widget? leading;

  /// Label color. Defaults to the primary text token.
  final Color foreground;

  /// Minimum button height. Defaults to 54, matching the primary button.
  final double minHeight;

  /// When true the button stretches to fill its parent. Defaults to false.
  final bool expand;

  /// Corner radius. Defaults to 12.
  final double radius;

  final bool? dark;

  Color _foreground(bool dark) => dark && foreground == LigtasColors.textPrimary
      ? LigtasColors.darkTextPrimary
      : foreground;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = this.dark ?? theme.brightness == Brightness.dark;
    final enabled = onPressed != null;

    final button = Container(
      constraints: BoxConstraints(minHeight: minHeight),
      decoration: BoxDecoration(
        color: dark ? LigtasColors.darkFieldBackground : LigtasColors.surface,
        border: Border.all(
          color: dark ? LigtasColors.darkBorder : LigtasColors.border,
          width: 1.5,
        ),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkResponse(
          splashFactory: InkRipple.splashFactory,
          splashColor: LigtasColors.primary.withValues(alpha: 0.14),
          highlightColor: LigtasColors.primary.withValues(alpha: 0.06),
          radius: 30,
          onTap: enabled ? onPressed : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Center(child: _buildChild(context, dark)),
          ),
        ),
      ),
    );

    if (expand) {
      return ConstrainedBox(
        constraints: const BoxConstraints(minWidth: double.infinity),
        child: button,
      );
    }
    return button;
  }

  Widget _buildChild(BuildContext context, bool dark) {
    final scheme = Theme.of(context).colorScheme;
    final labelStyle = LigtasTypography.button.copyWith(
      color: onPressed == null ? scheme.onSurfaceVariant : _foreground(dark),
    );

    if (leading == null) {
      return Text(label, style: labelStyle, textAlign: TextAlign.center);
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconTheme(
          data: IconThemeData(
            color: onPressed == null
                ? scheme.onSurfaceVariant
                : _foreground(dark),
            size: 20,
          ),
          child: leading!,
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(label, style: labelStyle, textAlign: TextAlign.center),
        ),
      ],
    );
  }
}
