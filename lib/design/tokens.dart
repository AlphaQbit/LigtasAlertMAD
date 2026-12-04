import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Central color palette for LigtasAlertMAD.
///
/// Source of truth: LigtasAlertWEB "login-matching PRO theme"
/// (public/css/admin.css + public/css/auth.css). Values verified in the
/// Phase 1 read-only audit; do not retint without re-checking the WEB CSS.
class LigtasColors {
  LigtasColors._();

  // ---------- Brand / primary ----------
  /// WEB --primary (login theme).
  static const primary = Color(0xFFE63946);

  /// WEB --primary-hover / --red-deep.
  static const primaryHover = Color(0xFFB91C2C);

  /// Top of the WEB primary button gradient (110deg).
  static const gradientStart = Color(0xFFF0505B);

  /// Bottom of the WEB primary button gradient (110deg).
  static const gradientEnd = Color(0xFFC4202F);

  /// The red gradient every WEB primary button and the active stat card use.
  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [gradientStart, gradientEnd],
    // CSS 110deg is 20deg clockwise from Flutter's left-to-right axis.
    transform: GradientRotation(math.pi / 9),
  );

  // ---------- Light surfaces ----------
  /// WEB --bg (login theme).
  static const background = Color(0xFFF5F6FA);

  /// WEB --surface.
  static const surface = Color(0xFFFFFFFF);

  /// WEB --border / --line.
  static const border = Color(0xFFE3E7EE);

  /// WEB --field: filled input background.
  static const fieldBackground = Color(0xFFF6F7FA);

  /// WEB --line-strong.
  static const lineStrong = Color(0xFFC7CED9);

  // ---------- Light text ----------
  /// WEB --ink / --text-primary (login theme).
  static const textPrimary = Color(0xFF141F33);

  /// WEB --muted / --text-secondary (login theme).
  static const textSecondary = Color(0xFF6B7686);

  /// WEB --faint: placeholder text.
  static const textFaint = Color(0xFF9AA3B1);

  // ---------- Status ----------
  /// WEB --danger: active alerts.
  static const statusActive = Color(0xFFEF4444);

  /// WEB --info: responding.
  static const statusResponding = Color(0xFF3B82F6);

  /// WEB --warning: acknowledged.
  static const statusAcknowledged = Color(0xFFF59E0B);

  /// WEB --ok-dot: resolved.
  static const statusResolved = Color(0xFF16A34A);

  /// WEB --ok-text.
  static const okText = Color(0xFF15803D);

  /// WEB --ok-bg.
  static const okBg = Color(0xFFDCFCE7);

  // ---------- Category accents (contacts / guidelines) ----------
  /// WEB data-category="medical".
  static const categoryMedical = Color(0xFF0EA5E9);

  /// WEB data-category="utilities".
  static const categoryUtilities = Color(0xFFEAB308);

  /// WEB data-category="disaster".
  static const categoryDisaster = Color(0xFF8B5CF6);

  /// WEB data-category="security".
  static const categorySecurity = Color(0xFF3B82F6);

  /// WEB data-category="fire".
  static const categoryFire = Color(0xFFEF4444);

  // ---------- Dark theme (WEB [data-theme="dark"]) ----------
  static const darkBackground = Color(0xFF0B1220);
  static const darkSurface = Color(0xFF10192A);
  static const darkBorder = Color(0xFF2A3548);
  static const darkFieldBackground = Color(0xFF141E31);
  static const darkLineStrong = Color(0xFF3E4C65);
  static const darkTrack = Color(0xFF1E2A3F);
  static const darkSoft = Color(0x0AFFFFFF); // WEB white at 4%.
  static const darkDot = Color(0x12FFFFFF); // WEB white at 7%.
  static const darkRedGlow = Color(0x33E63946);
  static const darkBlueGlow = Color(0x1F3B82F6);
  static const darkTextPrimary = Color(0xFFEEF1F7);
  static const darkTextSecondary = Color(0xFFA3AEC0);
  static const darkOkText = Color(0xFF6EE7B7);
  static const darkOkBg = Color(0x2410B981);

  // WEB dark .badge-sm foregrounds on translucent status fills.
  static const darkStatusActiveText = Color(0xFFFCA5A5);
  static const darkStatusRespondingText = Color(0xFF93C5FD);
  static const darkStatusAcknowledgedText = Color(0xFFFCD34D);
  static const darkStatusResolvedText = Color(0xFF86EFAC);

  // WEB auth.css uses separate faint, label and icon colors in dark mode.
  static const darkAuthFaint = Color(0xFF6F7A8C);
  static const darkAuthLabel = Color(0xFFCBD3E1);
  static const darkAuthIcon = Color(0xFF7D899C);

  /// WEB --ink (dark): header/footer band.
  static const ink = Color(0xFF070C16);

  /// WEB --ink (light): header/footer band.
  static const inkLight = Color(0xFF0E1A2E);

  /// Focus ring, matching WEB input focus `0 0 0 2px rgba(239,68,68,.2)`.
  static const focusRing = Color(0x33EF4444);
}
