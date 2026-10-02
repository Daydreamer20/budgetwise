import 'package:budgetwise/features/reports/domain/chart_palettes.dart';
import 'package:budgetwise/features/reports/presentation/chart_format.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('okabeItoPaletteColors', () {
    test('holds the eight canonical Okabe-Ito colors in order', () {
      expect(okabeItoPaletteColors.map((c) => c.toARGB32()).toList(), const [
        0xFFE69F00, // orange
        0xFF56B4E9, // sky blue
        0xFF009E73, // bluish green
        0xFFF0E442, // yellow
        0xFF0072B2, // blue
        0xFFD55E00, // vermilion
        0xFFCC79A7, // reddish purple
        0xFF999999, // gray
      ]);
    });

    test('all colors are fully opaque', () {
      for (final color in okabeItoPaletteColors) {
        expect(color.a, 1.0);
      }
    });
  });

  group('colorBlindSafePalette', () {
    test('zero and negative counts yield an empty palette', () {
      expect(colorBlindSafePalette(0), isEmpty);
      expect(colorBlindSafePalette(-3), isEmpty);
    });

    test('returns the first N Okabe-Ito colors for N <= 8', () {
      expect(colorBlindSafePalette(3).map((c) => c.toARGB32()).toList(), const [
        0xFFE69F00,
        0xFF56B4E9,
        0xFF009E73,
      ]);
      expect(colorBlindSafePalette(8), okabeItoPaletteColors);
    });

    test('cycles through the palette in canonical order past 8', () {
      final palette = colorBlindSafePalette(10);
      expect(palette.length, 10);
      for (var i = 0; i < 10; i++) {
        expect(palette[i], okabeItoPaletteColors[i % 8]);
      }
    });
  });

  group('chart color functions with colorBlindSafe', () {
    const scheme = ColorScheme.light();

    test('default (theme-derived) colors are unchanged', () {
      expect(incomeChartColor(scheme), scheme.primary);
      expect(expenseChartColor(scheme), scheme.error);
      expect(budgetLineChartColor(scheme), scheme.tertiary);
      final palette = chartPalette(scheme, 4);
      expect(palette.length, 4);
      // Hue-rotated around the theme primary: the first slice keeps the
      // primary hue (within float round-trip tolerance), and none of the
      // fixed Okabe-Ito colors leaks into the default path.
      expect(
        HSLColor.fromColor(palette[0]).hue,
        closeTo(HSLColor.fromColor(scheme.primary).hue, 0.5),
      );
      for (final color in palette) {
        expect(okabeItoPaletteColors, isNot(contains(color)));
      }
    });

    test('color-blind-safe flag returns the fixed Okabe-Ito colors', () {
      expect(
        incomeChartColor(scheme, colorBlindSafe: true),
        colorBlindSafeIncomeColor,
      );
      expect(
        expenseChartColor(scheme, colorBlindSafe: true),
        colorBlindSafeExpenseColor,
      );
      expect(
        budgetLineChartColor(scheme, colorBlindSafe: true),
        colorBlindSafeBudgetLineColor,
      );
      expect(
        incomeChartColor(scheme, colorBlindSafe: true).toARGB32(),
        0xFF0072B2,
      );
      expect(
        expenseChartColor(scheme, colorBlindSafe: true).toARGB32(),
        0xFFD55E00,
      );
      expect(
        budgetLineChartColor(scheme, colorBlindSafe: true).toARGB32(),
        0xFF009E73,
      );
    });

    test('color-blind-safe palette ignores the theme scheme', () {
      const dark = ColorScheme.dark();
      expect(
        chartPalette(scheme, 5, colorBlindSafe: true),
        chartPalette(dark, 5, colorBlindSafe: true),
      );
      expect(
        chartPalette(scheme, 5, colorBlindSafe: true),
        colorBlindSafePalette(5),
      );
    });

    test(
      'color-blind-safe income/expense pair is the canonical blue/vermilion',
      () {
        // The Okabe-Ito binary encoding: blue for income, vermilion for
        // expense — both drawn from the 8-color palette.
        expect(okabeItoPaletteColors, contains(colorBlindSafeIncomeColor));
        expect(okabeItoPaletteColors, contains(colorBlindSafeExpenseColor));
        expect(okabeItoPaletteColors, contains(colorBlindSafeBudgetLineColor));
      },
    );
  });
}
