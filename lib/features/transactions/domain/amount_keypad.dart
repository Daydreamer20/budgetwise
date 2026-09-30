import 'package:meta/meta.dart';

/// Keypad state for entering an amount as raw digits.
///
/// Digits accumulate as a plain digit string and convert directly to
/// integer minor units — never through `double`. The currency's fraction
/// digits fix the implicit decimal point: typing `1 0 5 0` with 2 fraction
/// digits yields 1050 minor units ($10.50); with 0 fraction digits (JPY)
/// it yields 1050 minor units (¥1050).
@immutable
class AmountKeypad {
  /// Creates a keypad for a currency with [fractionDigits] decimal places.
  const new({required this.fractionDigits, this.digits = ''})
    : assert(fractionDigits >= 0, 'fractionDigits cannot be negative');

  /// Creates a keypad prefilled from [minorUnits] (e.g. when editing an
  /// existing transaction).
  ///
  /// Throws [ArgumentError] for negative amounts.
  factory fromMinorUnits(int minorUnits, {required int fractionDigits}) {
    if (minorUnits < 0) {
      throw ArgumentError.value(
        minorUnits,
        'minorUnits',
        'cannot prefill a negative amount',
      );
    }
    return AmountKeypad(
      fractionDigits: fractionDigits,
      digits: minorUnits.toString(),
    );
  }

  /// Minor-unit digits of the currency (0 for JPY, 2 for USD, …).
  final int fractionDigits;

  /// Raw entered digits, most significant first. Empty means zero.
  ///
  /// Must contain only `0`–`9`; callers use [addDigit] or
  /// [AmountKeypad.fromMinorUnits] to guarantee this.
  final String digits;

  /// Maximum accepted digits; keeps [minorUnits] safely inside a 64-bit int.
  static const int maxDigits = 12;

  /// Appends [digit] (0–9); ignored once [maxDigits] is reached.
  AmountKeypad addDigit(int digit) {
    RangeError.checkValueInInterval(digit, 0, 9, 'digit');
    if (digits.length >= maxDigits) return this;
    return AmountKeypad(
      fractionDigits: fractionDigits,
      digits: '$digits$digit',
    );
  }

  /// Removes the last entered digit; no-op when empty.
  AmountKeypad backspace() => digits.isEmpty
      ? this
      : AmountKeypad(
          fractionDigits: fractionDigits,
          digits: digits.substring(0, digits.length - 1),
        );

  /// Clears all entered digits.
  AmountKeypad clear() => AmountKeypad(fractionDigits: fractionDigits);

  /// Whether any digit has been entered.
  bool get isEmpty => digits.isEmpty;

  /// The entered amount in minor units.
  int get minorUnits => digits.isEmpty ? 0 : int.parse(digits);
}
