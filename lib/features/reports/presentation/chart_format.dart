import 'package:budgetwise/core/money/money.dart';
import 'package:budgetwise/core/money/money_format.dart';
import 'package:budgetwise/features/reports/domain/chart_palettes.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Formats [minorUnits] of [currencyCode] with the app's money formatter.
String formatMinor(int minorUnits, String currencyCode, String locale) =>
    formatMoney(
      Money(minorUnits: minorUnits, currencyCode: currencyCode),
      locale: locale,
    );

/// Formats a percentage change in basis points (10000 = 100%) with one
/// decimal: `+12.5%`, `-3.0%`, `0.0%`.
///
/// A null change (undefined — no previous-period value, see
/// `percentChangeBasisPoints`) renders as the localized
/// "not available" placeholder. Integer math only, never double.
String formatChangePercent(int? basisPoints, AppLocalizations l10n) {
  if (basisPoints == null) return l10n.reportsCompareUndefined;
  final sign = basisPoints > 0 ? '+' : '';
  final whole = basisPoints ~/ 100;
  final frac = (basisPoints.abs() % 100) ~/ 10;
  return '$sign$whole.$frac%';
}

/// Compact axis-label formatting (e.g. `1.2K`).
///
/// Delegates to [formatCompactMoney] in core/money — the single home for
/// number formatting.
String compactMinor(int minorUnits, String currencyCode, String locale) =>
    formatCompactMoney(
      Money(minorUnits: minorUnits, currencyCode: currencyCode),
      locale: locale,
    );

/// Formats a net savings rate in basis points (10000 = 100%) with one
/// decimal: `80.0%`, `-20.0%`, `0.0%`.
///
/// A null rate (undefined — zero income, see `savingsRateBasisPoints` in
/// `domain/savings_rate.dart`) renders as the localized "not available"
/// placeholder. Unlike [formatChangePercent] there is no `+` sign: the
/// rate is a level, not a change. Integer math only, never double.
String formatSavingsRatePercent(int? basisPoints, AppLocalizations l10n) {
  if (basisPoints == null) return l10n.reportsCompareUndefined;
  final whole = basisPoints ~/ 100;
  final frac = (basisPoints.abs() % 100) ~/ 10;
  return '$whole.$frac%';
}

/// Income color for charts, from the theme (theme-aware, light/dark safe).
///
/// With [colorBlindSafe] the fixed Okabe-Ito blue replaces the theme
/// primary so the income/expense pair stays distinguishable under every
/// common color vision deficiency.
Color incomeChartColor(ColorScheme scheme, {bool colorBlindSafe = false}) =>
    colorBlindSafe ? colorBlindSafeIncomeColor : scheme.primary;

/// Expense color for charts, from the theme.
///
/// With [colorBlindSafe] the fixed Okabe-Ito vermilion replaces the
/// theme error color (the palette's safe stand-in for red).
Color expenseChartColor(ColorScheme scheme, {bool colorBlindSafe = false}) =>
    colorBlindSafe ? colorBlindSafeExpenseColor : scheme.error;

/// Budget reference-line color for charts, from the theme.
///
/// With [colorBlindSafe] the fixed Okabe-Ito bluish green replaces the
/// theme tertiary, contrasting with both the income blue and the expense
/// vermilion in the overlay chart.
Color budgetLineChartColor(ColorScheme scheme, {bool colorBlindSafe = false}) =>
    colorBlindSafe ? colorBlindSafeBudgetLineColor : scheme.tertiary;

/// Returns [count] visually distinct chart colors derived from [scheme].
///
/// Hues rotate evenly around the primary color, so the palette adapts to
/// light/dark mode and dynamic color instead of hardcoding brand colors.
/// With [colorBlindSafe] the theme-derived rotation is replaced by the
/// Okabe-Ito palette (see `domain/chart_palettes.dart`), which is
/// designed for color vision deficiency.
List<Color> chartPalette(
  ColorScheme scheme,
  int count, {
  bool colorBlindSafe = false,
}) {
  if (count <= 0) return const [];
  if (colorBlindSafe) return colorBlindSafePalette(count);
  final base = HSLColor.fromColor(scheme.primary);
  return [
    for (var i = 0; i < count; i++)
      base
          .withHue((base.hue + (i * 360 / count)) % 360)
          .withSaturation((base.saturation * 0.9).clamp(0.3, 1.0))
          .toColor(),
  ];
}
