import 'package:flutter/material.dart';

import 'tokens.dart';

/// Typography for LigtasAlertMAD.
///
/// WEB's final theme uses Bricolage Grotesque for display and system body fonts.
/// No licensed local display font is available; null uses Flutter's platform
/// default instead of naming an unbundled font. Existing light styles remain
/// compatible until the screen batches migrate their explicit colors.
class LigtasTypography {
  LigtasTypography._();

  /// Display headings: WEB display font uses weights 700-800 and negative
  /// letter spacing (-0.015em to -0.05em).
  static const String? displayFamily = null;

  /// Body: use the platform default, as in WEB's final system font stack.
  static const String? bodyFamily = null;

  /// Large display heading — WEB brand tagline / auth title (w700, -0.05em).
  static const TextStyle displayLarge = TextStyle(
    fontFamily: displayFamily,
    fontSize: 34,
    fontWeight: FontWeight.w800,
    letterSpacing: -1.7, // -0.05em at 34
    height: 1.05,
    color: LigtasColors.textPrimary,
  );

  /// Page / section title — WEB auth-title (w700, -0.05em).
  static const TextStyle displayMedium = TextStyle(
    fontFamily: displayFamily,
    fontSize: 26,
    fontWeight: FontWeight.w800,
    letterSpacing: -1.3,
    height: 1.05,
    color: LigtasColors.textPrimary,
  );

  /// Card / section heading — WEB section-title (w700-800, -0.04em).
  static const TextStyle displaySmall = TextStyle(
    fontFamily: displayFamily,
    fontSize: 20,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.8,
    height: 1.15,
    color: LigtasColors.textPrimary,
  );

  /// Stat number — WEB stat-number (w800, -0.05em).
  static const TextStyle statNumber = TextStyle(
    fontFamily: displayFamily,
    fontSize: 40,
    fontWeight: FontWeight.w800,
    letterSpacing: -2,
    height: 1,
    color: LigtasColors.textPrimary,
  );

  /// Subtitle under a title — WEB auth-subtitle (body, muted).
  static const TextStyle subtitle = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 15,
    fontWeight: FontWeight.w500,
    height: 1.55,
    color: LigtasColors.textSecondary,
  );

  /// Default body text.
  static const TextStyle body = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 1.5,
    color: LigtasColors.textPrimary,
  );

  /// Emphasized body (card values, list rows) — WEB detail-value (w700).
  static const TextStyle bodyStrong = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 16,
    fontWeight: FontWeight.w700,
    height: 1.5,
    color: LigtasColors.textPrimary,
  );

  /// Secondary body (labels, descriptions).
  static const TextStyle bodySecondary = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    height: 1.5,
    color: LigtasColors.textSecondary,
  );

  /// Button label — WEB primary button (w700, 0.01em).
  static const TextStyle button = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 16,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.2,
    color: Colors.white,
  );

  /// Field label — WEB input-label (w650 ~ w600, 0.84rem).
  static const TextStyle fieldLabel = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: LigtasColors.textPrimary,
  );

  /// Small caps-style micro label — WEB "YOUR LOCATION" eyebrows.
  static const TextStyle microLabel = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 11,
    fontWeight: FontWeight.w800,
    letterSpacing: 1,
    color: LigtasColors.textSecondary,
  );

  /// Badge / pill text — WEB badge (w700, 0.75rem).
  static const TextStyle badge = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 12,
    fontWeight: FontWeight.w700,
    color: Colors.white,
  );
}
