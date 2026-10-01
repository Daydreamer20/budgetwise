import 'dart:math' as math;

import 'package:budgetwise/core/money/currency.dart';
import 'package:budgetwise/core/money/money.dart';
import 'package:budgetwise/core/money/money_format.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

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

/// Compact axis-label formatting (e.g. `1.2K`): major units via
/// [NumberFormat.compact].
///
/// The `double` conversion is display-only — all money math stays in
/// integer minor units upstream of this function.
String compactMinor(int minorUnits, String currencyCode, String locale) {
  final digits = Currencies.of(currencyCode)?.fractionDigits ?? 2;
  final major = minorUnits / math.pow(10, digits);
  return NumberFormat.compact(locale: locale).format(major);
}

/// Income color for charts, from the theme (theme-aware, light/dark safe).
Color incomeChartColor(ColorScheme scheme) => scheme.primary;

/// Expense color for charts, from the theme.
Color expenseChartColor(ColorScheme scheme) => scheme.error;

/// Budget reference-line color for charts, from the theme.
Color budgetLineChartColor(ColorScheme scheme) => scheme.tertiary;

/// Returns [count] visually distinct chart colors derived from [scheme].
///
/// Hues rotate evenly around the primary color, so the palette adapts to
/// light/dark mode and dynamic color instead of hardcoding brand colors.
List<Color> chartPalette(ColorScheme scheme, int count) {
  if (count <= 0) return const [];
  final base = HSLColor.fromColor(scheme.primary);
  return [
    for (var i = 0; i < count; i++)
      base
          .withHue((base.hue + (i * 360 / count)) % 360)
          .withSaturation((base.saturation * 0.9).clamp(0.3, 1.0))
          .toColor(),
  ];
}
