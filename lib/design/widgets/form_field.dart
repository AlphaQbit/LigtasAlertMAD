import 'package:flutter/material.dart';

import '../tokens.dart';
import '../typography.dart';

/// A text field matching the WEB input style: filled `#F6F7FA` background,
/// 1.5px border, 14px radius, and a red focus ring.
///
/// Wraps [TextFormField] so it drops into existing forms without rewriting
/// validation, controllers, or obscure-text behaviour.
class LigtasTextField extends StatefulWidget {
  const LigtasTextField({
    super.key,
    this.controller,
    this.label,
    this.hint,
    this.prefixIcon,
    this.suffix,
    this.obscureText = false,
    this.onToggleObscure,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization,
    this.autocorrect = true,
    this.readOnly = false,
    this.onChanged,
    this.onFieldSubmitted,
    this.onSaved,
    this.validator,
    this.maxLines = 1,
    this.hintStyle,
    this.filled = true,
    this.fillColor,
    this.radius = 14,
    this.borderSideWidth = 1.5,
    this.focusColor,
    this.dark,
  });

  /// Controller for the underlying [TextFormField].
  final TextEditingController? controller;

  /// Label shown above the field. Pass null to omit.
  final String? label;

  /// Placeholder text inside the field.
  final String? hint;

  /// Icon rendered at the start of the field.
  final Widget? prefixIcon;

  /// Widget rendered at the end of the field (e.g. a password toggle).
  final Widget? suffix;

  /// Whether the text is hidden (password fields).
  final bool obscureText;

  /// Called when the user toggles visibility. Pass null to hide the toggle.
  final VoidCallback? onToggleObscure;

  /// Keyboard type passed through to [TextFormField].
  final TextInputType? keyboardType;

  /// Text input action passed through to [TextFormField].
  final TextInputAction? textInputAction;

  /// Text capitalization passed through to [TextFormField].
  final TextCapitalization? textCapitalization;

  /// Whether autocorrect is enabled. Defaults to true.
  final bool autocorrect;

  /// Whether the field is read-only.
  final bool readOnly;

  /// Called when the text changes.
  final ValueChanged<String>? onChanged;

  /// Called when the user submits the field.
  final ValueChanged<String>? onFieldSubmitted;

  /// Saved callback passed through to [TextFormField].
  final FormFieldSetter<String>? onSaved;

  /// Validation callback passed through to [TextFormField].
  final FormFieldValidator<String>? validator;

  /// Maximum lines. Defaults to 1.
  final int? maxLines;

  /// Hint style override.
  final TextStyle? hintStyle;

  /// Whether the field uses a filled background. Defaults to true.
  final bool filled;

  /// Background fill color. Defaults to [LigtasColors.fieldBackground].
  final Color? fillColor;

  /// Corner radius. Defaults to 14.
  final double radius;

  /// Border width. Defaults to 1.5.
  final double borderSideWidth;

  /// Focus border color. Defaults to [LigtasColors.primary].
  final Color? focusColor;

  /// Defaults to the application theme; explicit overrides remain supported.
  final bool? dark;

  @override
  State<LigtasTextField> createState() => _LigtasTextFieldState();
}

class _LigtasTextFieldState extends State<LigtasTextField> {
  late bool _obscure = widget.obscureText;
  bool get _dark =>
      widget.dark ?? Theme.of(context).brightness == Brightness.dark;

  void _toggle() {
    setState(() => _obscure = !_obscure);
    widget.onToggleObscure?.call();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final focus =
        widget.focusColor ??
        (widget.dark == null
            ? scheme.primary
            : (_dark ? LigtasColors.statusActive : LigtasColors.primary));

    final effectiveSuffix =
        widget.suffix ??
        (widget.onToggleObscure != null ? _buildToggle(focus) : null);

    final field = SizedBox(
      // 54 is the normal-size design height. It has to grow with the text
      // scaler or a 2x label is clipped by the fixed box.
      height: widget.maxLines == null
          ? MediaQuery.textScalerOf(context).scale(54).clamp(54.0, 96.0)
          : null,
      child: TextFormField(
        controller: widget.controller,
        obscureText: _obscure,
        obscuringCharacter: '*',
        autocorrect: widget.autocorrect,
        readOnly: widget.readOnly,
        enabled: true,
        textCapitalization:
            widget.textCapitalization ?? TextCapitalization.none,
        textInputAction: widget.textInputAction ?? TextInputAction.next,
        style: LigtasTypography.bodyStrong.copyWith(
          color: widget.dark == null
              ? scheme.onSurface
              : (_dark
                    ? LigtasColors.darkTextPrimary
                    : LigtasColors.textPrimary),
        ),
        onChanged: widget.onChanged,
        onFieldSubmitted: widget.onFieldSubmitted,
        onSaved: widget.onSaved,
        validator: widget.validator,
        maxLines: widget.maxLines,
        keyboardType: widget.keyboardType,
        decoration: _inputDecoration(effectiveSuffix, focus),
      ),
    );

    if (widget.label == null) return field;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: Text(
            widget.label!,
            style: LigtasTypography.fieldLabel.copyWith(
              color: widget.dark == null
                  ? scheme.onSurface
                  : (_dark
                        ? LigtasColors.darkAuthLabel
                        : LigtasColors.textPrimary),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Semantics(label: widget.label, child: field),
      ],
    );
  }

  Widget _buildToggle(Color focusColor) {
    return IconButton(
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      icon: Icon(
        _obscure ? Icons.visibility_off_rounded : Icons.visibility_rounded,
        size: 20,
        color: widget.dark == null
            ? Theme.of(context).colorScheme.onSurfaceVariant
            : (_dark
                  ? LigtasColors.darkTextSecondary
                  : LigtasColors.textSecondary),
      ),
      onPressed: _toggle,
      tooltip: _obscure ? 'Show password' : 'Hide password',
    );
  }

  InputDecoration _inputDecoration(Widget? suffix, Color focusColor) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return InputDecoration(
      filled: widget.filled,
      fillColor:
          widget.fillColor ??
          (_dark
              ? LigtasColors.darkFieldBackground
              : LigtasColors.fieldBackground),
      hintText: widget.hint,
      hintStyle:
          widget.hintStyle ??
          LigtasTypography.bodySecondary.copyWith(
            color: widget.dark == null
                ? scheme.onSurfaceVariant
                : (_dark
                      ? LigtasColors.darkTextSecondary
                      : LigtasColors.textSecondary),
          ),
      errorStyle: widget.dark == null
          ? TextStyle(color: scheme.error)
          : (_dark ? const TextStyle(color: Color(0xFFFCA5A5)) : null),
      errorMaxLines: 3,
      prefixIcon: widget.prefixIcon != null
          ? IconTheme(
              data: IconThemeData(
                color: widget.dark == null
                    ? scheme.onSurfaceVariant
                    : (_dark
                          ? LigtasColors.darkTextSecondary
                          : LigtasColors.textSecondary),
                size: 20,
              ),
              child: widget.prefixIcon!,
            )
          : null,
      suffixIcon: suffix,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(widget.radius),
        borderSide: BorderSide(
          color: widget.dark == null
              ? scheme.outlineVariant
              : (_dark ? LigtasColors.darkBorder : LigtasColors.border),
          width: widget.borderSideWidth,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(widget.radius),
        borderSide: BorderSide(
          color: widget.dark == null
              ? scheme.outlineVariant
              : (_dark ? LigtasColors.darkBorder : LigtasColors.border),
          width: widget.borderSideWidth,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(widget.radius),
        borderSide: BorderSide(color: focusColor, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(widget.radius),
        borderSide: BorderSide(
          color: widget.dark == null ? scheme.error : LigtasColors.primary,
          width: 1.5,
        ),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(widget.radius),
        borderSide: BorderSide(
          color: widget.dark == null ? scheme.error : LigtasColors.primary,
          width: 2,
        ),
      ),
    );
  }
}
