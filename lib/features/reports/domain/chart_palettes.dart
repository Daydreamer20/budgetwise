import 'package:flutter/material.dart';

/// The Okabe-Ito color-blind-safe palette, in canonical order.
///
/// Designed by Masataka Okabe and Kei Ito to stay readable under every
/// common form of color vision deficiency (deuteranopia, protanopia,
/// tritanopia) on both light and dark backgrounds. The canonical order
/// maximizes the perceptual distance between adjacent colors, so the
/// first N entries are the most distinct N-color subset.
const List<Color> okabeItoPaletteColors = <Color>[
  Color(0xFFE69F00), // orange
  Color(0xFF56B4E9), // sky blue
  Color(0xFF009E73), // bluish green
  Color(0xFFF0E442), // yellow
  Color(0xFF0072B2), // blue
  Color(0xFFD55E00), // vermilion
  Color(0xFFCC79A7), // reddish purple
  Color(0xFF999999), // gray
];

/// Income color under the color-blind-safe chart palette: Okabe-Ito blue.
///
/// Paired with [colorBlindSafeExpenseColor] — the blue/vermilion pair is
/// the palette's canonical binary encoding, distinguishable under every
/// common color vision deficiency.
const Color colorBlindSafeIncomeColor = Color(0xFF0072B2);

/// Expense color under the color-blind-safe chart palette: Okabe-Ito
/// vermilion (the palette's safe stand-in for red).
const Color colorBlindSafeExpenseColor = Color(0xFFD55E00);

/// Budget reference-line color under the color-blind-safe chart palette:
/// Okabe-Ito bluish green.
///
/// Chosen to contrast with both the income blue and the expense
/// vermilion in the overlay chart's three-way encoding.
const Color colorBlindSafeBudgetLineColor = Color(0xFF009E73);

/// Returns [count] colors from the color-blind-safe palette.
///
/// Colors walk [okabeItoPaletteColors] in canonical order, cycling when
/// [count] exceeds the palette length; because the canonical order keeps
/// adjacent colors maximally distinct, the first N colors are the best
/// N-color subset for any N up to 8.
List<Color> colorBlindSafePalette(int count) {
  if (count <= 0) return const [];
  return [
    for (var i = 0; i < count; i++)
      okabeItoPaletteColors[i % okabeItoPaletteColors.length],
  ];
}
