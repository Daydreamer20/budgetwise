import 'dart:math' as math;

import 'package:budgetwise/core/money/currency.dart';
import 'package:budgetwise/core/money/money.dart';
import 'package:intl/intl.dart';

/// Placeholder rendered in place of every money amount while privacy
/// mode is on (PLAN.md L2). A symbol, not a word, so it needs no
/// localization and never leaks magnitude (unlike `***.**`).
const String privacyMaskedAmount = '•••';

/// Formats [money] for display in [locale] (defaults to the system locale).
///
/// The conversion is done with integer arithmetic only — the minor units
/// are never passed through `double`, so even values beyond 2^53 render
/// exactly. Grouping separators, the decimal separator, the minus sign,
/// and the currency symbol placement all follow [locale] conventions
/// (e.g. `$10.50` in en_US, `10,50 €` in de_DE).
///
/// Unknown currency codes fall back to the code itself as the symbol with
/// 2 fraction digits.
String formatMoney(Money money, {String? locale}) {
  final currency = Currencies.of(money.currencyCode);
  final digits = currency?.fractionDigits ?? 2;
  final symbol = currency?.symbol ?? money.currencyCode;
  final symbols = NumberFormat.decimalPattern(locale).symbols;

  // Locale-aware symbol placement: probe intl's currency pattern with a
  // placeholder symbol and reuse its affixes (handles '¤0', '0 ¤', ...).
  final probe = NumberFormat.currency(
    locale: locale,
    symbol: '¤',
    decimalDigits: 0,
  ).format(0);
  final numberInProbe = probe.replaceAll('¤', '').trim();
  final probeIndex = probe.indexOf(numberInProbe);
  final prefix = probe.substring(0, probeIndex).replaceAll('¤', symbol);
  final suffix = probe
      .substring(probeIndex + numberInProbe.length)
      .replaceAll('¤', symbol);

  final isNegative = money.isNegative;
  var units = money.minorUnits.abs();

  var fraction = '';
  if (digits > 0) {
    final divisor = _pow10(digits);
    final minorPart = (units % divisor).toString().padLeft(digits, '0');
    fraction = '${symbols.DECIMAL_SEP}$minorPart';
    units ~/= divisor;
  }

  // intl formats ints exactly (no double involved).
  final number =
      '${NumberFormat.decimalPattern(locale).format(units)}$fraction';
  final unsigned = '$prefix$number$suffix';
  return isNegative ? '${symbols.MINUS_SIGN}$unsigned' : unsigned;
}

/// 10^`n` as an int.
int _pow10(int n) {
  var result = 1;
  for (var i = 0; i < n; i++) {
    result *= 10;
  }
  return result;
}

/// Compact display form (e.g. `1.2K`) for chart axis labels: major units
/// via [NumberFormat.compact], without a currency symbol.
///
/// The `double` conversion is display-only — all money math stays in
/// integer minor units upstream of this function.
String formatCompactMoney(Money money, {String? locale}) {
  final digits = Currencies.of(money.currencyCode)?.fractionDigits ?? 2;
  final major = money.minorUnits / math.pow(10, digits);
  return NumberFormat.compact(locale: locale).format(major);
}
