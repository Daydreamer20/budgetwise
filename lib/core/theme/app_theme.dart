import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:flutter/material.dart';

/// Seed color for the BudgetWise Material 3 color schemes.
///
/// A deep green-teal: evokes money and growth, and generates accessible
/// light/dark schemes via [ColorScheme.fromSeed].
const Color kSeedColor = Color(0xFF0B6E4F);

/// Builds the Material 3 [ThemeData] for BudgetWise.
///
/// Pass the schemes supplied by `DynamicColorBuilder` (Android 12+) to honor
/// the user's wallpaper colors; otherwise seed-generated schemes are used.
/// Typography follows the default Material 3 type scale; spacing comes from
/// [AppSpacing].
abstract final class AppTheme {
  /// Light theme, optionally based on a dynamic [ColorScheme].
  static ThemeData light([ColorScheme? dynamicLight]) {
    return _build(dynamicLight ?? ColorScheme.fromSeed(seedColor: kSeedColor));
  }

  /// Dark theme, optionally based on a dynamic [ColorScheme].
  static ThemeData dark([ColorScheme? dynamicDark]) {
    return _build(
      dynamicDark ??
          ColorScheme.fromSeed(
            seedColor: kSeedColor,
            brightness: Brightness.dark,
          ),
    );
  }

  static ThemeData _build(ColorScheme scheme) {
    return ThemeData(
      colorScheme: scheme,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surfaceContainer,
        foregroundColor: scheme.onSurface,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: TextStyle(color: scheme.onInverseSurface),
      ),
    );
  }
}
