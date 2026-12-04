import 'package:flutter/material.dart';

import '../tokens.dart';
import '../typography.dart';

/// A primary action button: red gradient, white bold text.
///
/// Mirrors the WEB `.btn-primary` / `#contactsTab .contacts-primary-button`:
/// `linear-gradient(110deg, #F0505B, #C4202F)`, 14px radius, 54px min height,
/// and a loading spinner while [loading].
class LigtasPrimaryButton extends StatelessWidget {
  const LigtasPrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.loading = false,
    this.leading,
    this.minHeight = 54,
    this.expand = false,
    this.enabledAppearance,
  });

  /// Button label, rendered in white bold text.
  final String label;

  /// Null disables the button. While [loading], taps are ignored too.
  final VoidCallback? onPressed;

  /// When true the button shows a spinner and ignores taps.
  final bool loading;

  /// Optional icon rendered before the label.
  final Widget? leading;

  /// Minimum button height. Defaults to 54, matching the WEB primary button.
  final double minHeight;

  /// When true the button stretches to fill its parent. Defaults to false.
  final bool expand;

  /// Visual state only: hold-to-send handles input outside this button.
  final bool? enabledAppearance;

  bool get _enabled => !loading && onPressed != null;

  /// Whether the primary (red) fill is painted. [enabledAppearance] wins when
  /// the caller drives the visuals from its own state (the home screen handles
  /// input outside this button); otherwise a non-null [onPressed] means
  /// enabled. Loading always paints the fill so the white spinner stays
  /// visible instead of disappearing into the disabled gray.
  bool get _active => loading || (enabledAppearance ?? onPressed != null);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final active = _active;
    final button = Container(
      constraints: BoxConstraints(minHeight: minHeight),
      decoration: BoxDecoration(
        gradient: active ? LigtasColors.primaryGradient : null,
        color: active ? null : scheme.surfaceContainerHighest,
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        boxShadow: active
            ? [
                BoxShadow(
                  color: LigtasColors.primaryHover.withValues(alpha: 0.30),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ]
            : const [],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkResponse(
          splashFactory: InkRipple.splashFactory,
          splashColor: Colors.white.withValues(alpha: 0.22),
          highlightColor: Colors.white.withValues(alpha: 0.10),
          radius: 30,
          onTap: _enabled ? onPressed : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Center(child: _buildChild(Theme.of(context).colorScheme)),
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

  Widget _buildChild(ColorScheme scheme) {
    final disabled = !_active;
    if (loading) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              label,
              style: LigtasTypography.button,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      );
    }

    final foreground = disabled ? scheme.onSurfaceVariant : Colors.white;
    if (leading != null) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconTheme(
            data: IconThemeData(
              color: disabled ? scheme.onSurfaceVariant : Colors.white,
            ),
            child: leading!,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              style: LigtasTypography.button.copyWith(
                color: disabled ? foreground : Colors.white,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      );
    }

    return Text(
      label,
      style: LigtasTypography.button.copyWith(
        color: disabled ? foreground : Colors.white,
      ),
    );
  }
}
