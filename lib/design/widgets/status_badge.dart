import 'package:flutter/material.dart';

import '../tokens.dart';
import '../typography.dart';

/// A pill-shaped status badge matching the WEB `.badge`.
///
/// Supports the four alert statuses the backend returns:
/// active, responding, acknowledged, resolved. An unknown status string
/// renders as a neutral pill with the raw value so a future status never
/// crashes the UI. The backend values are never rewritten.
class LigtasStatusBadge extends StatelessWidget {
  const LigtasStatusBadge({
    super.key,
    required this.status,
    this.icon,
    this.dark,
  });

  /// Raw status string from the backend, e.g. "active".
  final String status;

  /// Optional icon rendered before the label, e.g. a Lucide icon widget.
  final Widget? icon;

  final bool? dark;

  static const _darkForegrounds = {
    'active': LigtasColors.darkStatusActiveText,
    'responding': LigtasColors.darkStatusRespondingText,
    'acknowledged': LigtasColors.darkStatusAcknowledgedText,
    'resolved': LigtasColors.darkStatusResolvedText,
  };

  /// Badge background per known status; neutral grey for anything else.
  static const Map<String, Color> _backgrounds = {
    'active': LigtasColors.statusActive,
    'responding': LigtasColors.statusResponding,
    'acknowledged': LigtasColors.statusAcknowledged,
    'resolved': LigtasColors.statusResolved,
  };

  /// Capitalized label for known statuses; the raw string otherwise.
  static const Map<String, String> _labels = {
    'active': 'Active',
    'responding': 'Responding',
    'acknowledged': 'Acknowledged',
    'resolved': 'Resolved',
  };

  @override
  Widget build(BuildContext context) {
    final dark = this.dark ?? Theme.of(context).brightness == Brightness.dark;
    final background = _backgrounds[status] ?? LigtasColors.lineStrong;
    final label = _labels[status] ?? status;
    final foreground = dark
        ? (_darkForegrounds[status] ?? LigtasColors.darkTextSecondary)
        : (_backgrounds[status] != null
              ? LigtasColors.ink
              : LigtasColors.textPrimary);
    // Scale the badge with text so an unknown, long status label stays
    // readable at 2x instead of shrinking to an unreadable pill. The icon
    // follows the same scale so it never outgrows the text.
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final horizontal = (10 * scale).clamp(6.0, 16.0);
    final vertical = (5 * scale).clamp(3.0, 10.0);
    final iconSize = (12 * scale).clamp(8.0, 18.0);

    return Container(
      padding: EdgeInsets.symmetric(horizontal: horizontal, vertical: vertical),
      decoration: BoxDecoration(
        color: dark
            ? (_backgrounds[status]?.withValues(alpha: .18) ??
                  LigtasColors.darkTrack)
            : background,
        borderRadius: const BorderRadius.all(Radius.circular(999)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            IconTheme(
              data: IconThemeData(color: foreground, size: iconSize),
              child: icon!,
            ),
            SizedBox(width: 5 * scale),
          ],
          Flexible(
            child: Text(
              label,
              style: LigtasTypography.badge.copyWith(
                color: foreground,
                fontSize: 12 * scale,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
