/// Spacing tokens on a 4pt grid.
///
/// Use these instead of hardcoded padding/margin values so spacing stays
/// consistent across the app.
abstract final class AppSpacing {
  /// 4pt — tight gaps (e.g. icon to label).
  static const double xs = 4;

  /// 8pt — compact gaps (e.g. between list tiles).
  static const double sm = 8;

  /// 16pt — default padding (e.g. screen edges, card insets).
  static const double md = 16;

  /// 24pt — section separation.
  static const double lg = 24;

  /// 32pt — large separation (e.g. between screen sections).
  static const double xl = 32;

  /// 48pt — extra-large separation (e.g. empty-state breathing room).
  static const double xxl = 48;
}
