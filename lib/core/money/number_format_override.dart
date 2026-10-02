/// Decimal/thousands separator overrides for money formatting (PLAN.md A3).
///
/// The default [NumberFormatOption.followLocale] formats numbers with the
/// app locale's separators (via `intl`); the explicit styles pin the
/// separators regardless of locale. Symbol placement still follows the
/// app locale — only the separators change.
///
/// Money math is untouched: separators are a display-layer concern.
class NumberSeparators {
  /// Creates an explicit separator pair.
  const new({required this.decimal, required this.group});

  /// The decimal separator (e.g. `'.'` in `1,234.56`).
  final String decimal;

  /// The thousands-group separator (e.g. `','` in `1,234.56`).
  final String group;
}

/// The number-format choices offered in settings.
enum NumberFormatOption {
  /// Use the app locale's separators.
  followLocale,

  /// `1,234.56` — US/UK style.
  usStyle,

  /// `1.234,56` — continental-European style.
  europeanStyle,

  /// `1 234,56` — space-grouped style.
  spaceStyle;

  /// The explicit separators for this option, or null when the app
  /// locale's separators apply ([followLocale]).
  NumberSeparators? get separators => switch (this) {
    NumberFormatOption.followLocale => null,
    NumberFormatOption.usStyle => const NumberSeparators(
      decimal: '.',
      group: ',',
    ),
    NumberFormatOption.europeanStyle => const NumberSeparators(
      decimal: ',',
      group: '.',
    ),
    NumberFormatOption.spaceStyle => const NumberSeparators(
      decimal: ',',
      group: ' ',
    ),
  };
}
