import 'package:flutter/material.dart';

import 'design/tokens.dart';

// ponytail: these are the original app-wide color names. They now delegate to
// the WEB-derived design tokens, so screens keep compiling while the palette
// matches LigtasAlertWEB. New code should use LigtasColors directly.
const kPrimary = LigtasColors.primary;
const kBorder = LigtasColors.border;
const kTextPrimary = LigtasColors.textPrimary;
const kTextSecondary = LigtasColors.textSecondary;
const kSurface = LigtasColors.surface;
const kBg = LigtasColors.background;
const kOkBg = LigtasColors.okBg;
const kOkDot = LigtasColors.statusResolved;
const kOkText = LigtasColors.okText;

OutlineInputBorder outlineBorder(double radius, {Color color = kBorder, double width = 1}) =>
    OutlineInputBorder(
      borderRadius: BorderRadius.circular(radius),
      borderSide: BorderSide(color: color, width: width),
    );

/// The three borders every text field in this app shares. The focused edge
/// is always kPrimary at 2px; only the corner radius varies between screens,
/// so [radius] is the only thing that changes call to call.
OutlineInputBorder kFieldBorder(double radius, {bool focused = false}) =>
    outlineBorder(radius, color: focused ? kPrimary : kBorder, width: focused ? 2 : 1);

const alertTypes = <({String type, IconData icon})>[
  (type: 'Lockdown', icon: Icons.lock),
  (type: 'Fire', icon: Icons.local_fire_department),
  (type: 'Medical', icon: Icons.local_hospital),
  (type: 'Evacuation', icon: Icons.exit_to_app),
];

const facilities = <({String id, String label})>[
  (id: 'building-a', label: 'MCC MAIN'),
  (id: 'building-b', label: 'MCC MADAPDAP'),
  (id: 'campus', label: 'Campus'),
];

// Where the Laravel backend lives.
//
// localhost works for Chrome and desktop. An Android emulator needs the host
// alias instead, and a physical phone needs your machine's LAN address:
//
//   flutter run -d chrome                                  -> localhost
//   flutter run --dart-define=LIGTAS_API_BASE=http://10.0.2.2:8000   (emulator)
//   flutter run --dart-define=LIGTAS_API_BASE=http://192.168.1.5:8000 (phone)
//
// ponytail: one constant, overridden at build time. Move to a real env
// config package only once you are deploying to actual users.
const String kApiBase = String.fromEnvironment(
  'LIGTAS_API_BASE',
  defaultValue: 'http://localhost:8000',
);

// Hold-to-confirm duration for the SEND ALERT button.
const Duration kHoldDuration = Duration(milliseconds: 1000);

// Polling interval for alert status updates.
const Duration kPollInterval = Duration(seconds: 5);

// Maximum polling delay for exponential backoff.
const Duration kMaxPollDelay = Duration(seconds: 60);

// Hold-to-confirm active color for the SEND ALERT button.
// ponytail: the old hand-picked #B91C1C is superseded by the WEB hover shade,
// which is the same "primary darkened while pressed" relationship.
const Color kHoldActive = LigtasColors.primaryHover;

// Alert lifecycle, mirroring Alert::TRANSITIONS on the Laravel side.
const String kStatusActive = 'active';
const String kStatusResponding = 'responding';
const String kStatusAcknowledged = 'acknowledged';
const String kStatusResolved = 'resolved';

/// Human-readable status for the rescuee, in the app's own voice.
const Map<String, String> kStatusMessages = {
  kStatusActive: 'Help is on the way. Stay where you are.',
  kStatusResponding: 'Responders are on their way to you.',
  kStatusAcknowledged: 'Your alert was received. Responders are responding.',
  kStatusResolved: 'This emergency has been resolved. Stay safe.',
};

/// Shows a floating error snack bar using the app's dark text color.
/// Shared by login and home pages so the error look stays in one place.
void showErrorBar(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: kTextPrimary,
      behavior: SnackBarBehavior.floating,
    ),
  );
}