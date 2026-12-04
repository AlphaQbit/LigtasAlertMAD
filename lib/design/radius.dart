/// Border-radius scale for LigtasAlertMAD, matching WEB values.
///
/// WEB uses 10-12px for controls, 14-18px for cards/inputs,
/// 20-26px for large panels, and 9999px for pills.
class LigtasRadius {
  LigtasRadius._();

  /// Small controls: chips, small buttons, avatars.
  static const double s = 8;

  /// Buttons, list items — WEB .btn / .nav-tab.
  static const double m = 12;

  /// Inputs, standard cards — WEB .form-input (14) / .alert-card (16).
  static const double l = 16;

  /// Large cards, dialogs — WEB .responder-card / .contacts-dialog (20).
  static const double xl = 20;

  /// Hero panels — WEB .auth-form-wrapper (26, rounded down).
  static const double xxl = 24;

  /// Pills, badges, dots — WEB .badge (9999px).
  static const double pill = 999;

  // Exact WEB sizes, without changing the legacy scale used by current screens.
  static const double control = 14;
  static const double alertCard = 18;
  static const double panel = 22;
  static const double authCard = 26;
}
