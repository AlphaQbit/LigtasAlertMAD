import 'package:flutter/material.dart';

import '../tokens.dart';
import '../typography.dart';
import 'status_badge.dart';

/// An alert card matching the WEB `.alert-card`.
///
/// Surface background, 18px radius, 6px status-colored left border,
/// title + status badge header, and flexible child content.
///
/// Does not include admin-only status-management actions — those belong on
/// the rescuee status screen, not here.
class LigtasAlertCard extends StatelessWidget {
  const LigtasAlertCard({
    super.key,
    required this.title,
    this.status,
    this.statusIcon,
    this.accent,
    this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 18,
    this.onTap,
    this.dark,
  });

  /// Alert title/type, shown in the display font.
  final String title;

  /// Optional status string. When provided, a [LigtasStatusBadge] renders
  /// in the header and drives the left border color.
  final String? status;

  /// Optional icon for the status badge.
  final Widget? statusIcon;

  /// Left border color override. Defaults to the status color when
  /// [status] is known, otherwise the primary red.
  final Color? accent;

  /// Optional content below the header.
  final Widget? child;

  /// Inner padding. Defaults to 16.
  final EdgeInsetsGeometry padding;

  /// Corner radius. Defaults to 18.
  final double radius;

  /// Optional tap handler.
  final VoidCallback? onTap;

  final bool? dark;

  Color get _accent => accent ?? _statusColor(status);

  static Color _statusColor(String? status) => switch (status) {
    'active' => LigtasColors.statusActive,
    'responding' => LigtasColors.statusResponding,
    'acknowledged' => LigtasColors.statusAcknowledged,
    'resolved' => LigtasColors.statusResolved,
    _ => LigtasColors.primary,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = this.dark ?? theme.brightness == Brightness.dark;
    final color = _accent;

    // Use a container-with-container approach to achieve left border + borderRadius
    // without the "non-uniform border colors with borderRadius" limitation.
    final card = Container(
      padding: this.dark != false
          ? const EdgeInsets.only(left: 6)
          : EdgeInsets.zero,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.35 : 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: this.dark == null
              ? (theme.cardTheme.color ?? scheme.surface)
              : (dark
                    ? Color.alphaBlend(
                        color.withValues(alpha: .1),
                        LigtasColors.darkSurface,
                      )
                    : LigtasColors.surface),
          border: Border.all(
            color: this.dark == null
                ? scheme.outlineVariant
                : (dark ? LigtasColors.darkBorder : LigtasColors.border),
            width: 1,
          ),
          borderRadius: BorderRadius.circular(radius - 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (this.dark != false)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: LigtasTypography.displaySmall.copyWith(
                      color: this.dark == null
                          ? scheme.onSurface
                          : (dark
                                ? LigtasColors.darkTextPrimary
                                : LigtasColors.textPrimary),
                    ),
                  ),
                  if (status != null) ...[
                    const SizedBox(height: 12),
                    LigtasStatusBadge(
                      status: status!,
                      icon: statusIcon,
                      dark: dark,
                    ),
                  ],
                ],
              )
            else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(title, style: LigtasTypography.displaySmall),
                  ),
                  if (status != null) ...[
                    const SizedBox(width: 8),
                    LigtasStatusBadge(
                      status: status!,
                      icon: statusIcon,
                      dark: dark,
                    ),
                  ],
                ],
              ),
            if (child != null) ...[const SizedBox(height: 12), child!],
          ],
        ),
      ),
    );

    if (onTap == null) return card;

    return Material(
      color: Colors.transparent,
      child: InkResponse(
        splashFactory: InkRipple.splashFactory,
        splashColor: LigtasColors.primary.withValues(alpha: 0.14),
        highlightColor: LigtasColors.primary.withValues(alpha: 0.06),
        radius: 30,
        onTap: onTap,
        child: card,
      ),
    );
  }
}
