import 'package:budgetwise/core/money/money.dart';

/// Exact amount parsing for CSV import — never `double`.
///
/// [parseImportAmount] handles human-formatted decimals (configurable
/// decimal/thousands separators, currency symbols, parenthesized
/// negatives); [parseImportMinorUnits] handles exact integer minor-unit
/// columns (the format the reports CSV export writes, so an export can be
/// re-imported losslessly). Both throw [FormatException] on malformed
/// input.
///
/// Pure Dart — no Flutter imports.

/// The decimal separator used in an amount column.
enum DecimalSeparator {
  /// `.` (e.g. `1,234.56`)
  dot,

  /// `,` (e.g. `1.234,56`)
  comma,
}

/// The thousands separator used in an amount column.
enum ThousandsSeparator {
  /// No grouping separator.
  none,

  /// `,` (e.g. `1,234.56`)
  comma,

  /// `.` (e.g. `1.234,56`)
  dot,

  /// Space or non-breaking space (e.g. `1 234,56`)
  space,

  /// `'` (e.g. `1'234.56`)
  apostrophe,
}

/// Parses a human-formatted decimal amount into integer minor units of
/// [currencyCode].
///
/// Steps, all exact: trim; recognize parenthesized negatives (`(12.50)`
/// means −12.50); strip surrounding whitespace and common currency
/// symbols; strip the thousands separator; normalize the decimal
/// separator to `.`; then [Money.fromMajorUnits] parses digit-by-digit
/// (half-up on excess fraction digits, never `double`).
///
/// Throws [FormatException] for anything malformed (including a thousands
/// separator identical to the decimal separator — the input is
/// ambiguous), and [ArgumentError] for an unsupported [currencyCode].
int parseImportAmount(
  String raw, {
  required DecimalSeparator decimalSeparator,
  required ThousandsSeparator thousandsSeparator,
  required String currencyCode,
}) {
  var text = raw.trim();
  if (text.isEmpty) {
    throw FormatException('Empty amount', raw);
  }
  var negative = false;
  if (text.startsWith('(') && text.endsWith(')')) {
    negative = true;
    text = text.substring(1, text.length - 1).trim();
  }
  // Strip edge currency symbols and whitespace: "$1,234.56", "1.234,56 €".
  text = text.replaceAll(RegExp(r'^[$€£¥₹₩\s]+|[$€£¥₹₩\s]+$'), '');
  if (text.isEmpty) {
    throw FormatException('Empty amount', raw);
  }
  final decimalChar = decimalSeparator == DecimalSeparator.dot ? '.' : ',';
  final thousandsChar = switch (thousandsSeparator) {
    ThousandsSeparator.none => null,
    ThousandsSeparator.comma => ',',
    ThousandsSeparator.dot => '.',
    ThousandsSeparator.space => ' ',
    ThousandsSeparator.apostrophe => "'",
  };
  if (thousandsChar == decimalChar) {
    throw FormatException(
      'Ambiguous separators: thousands and decimal are both '
      '"$decimalChar"',
      raw,
    );
  }
  if (thousandsChar != null) {
    if (thousandsChar == ' ') {
      // Non-breaking spaces (U+00A0) are common in bank exports.
      text = text.replaceAll('\u00A0', '').replaceAll(' ', '');
    } else {
      text = text.replaceAll(thousandsChar, '');
    }
  }
  if (decimalChar != '.') {
    text = text.replaceAll(decimalChar, '.');
  }
  if (negative) text = '-$text';
  return Money.fromMajorUnits(text, currencyCode).minorUnits;
}

/// Parses an exact integer minor-unit amount (e.g. `1250` for $12.50).
///
/// This is the column format the CSV export writes, so re-importing an
/// export is lossless. The configured thousands separator is stripped
/// for leniency; anything else that is not an optionally-signed integer
/// throws [FormatException].
int parseImportMinorUnits(
  String raw, {
  required ThousandsSeparator thousandsSeparator,
}) {
  var text = raw.trim();
  final thousandsChar = switch (thousandsSeparator) {
    ThousandsSeparator.none => null,
    ThousandsSeparator.comma => ',',
    ThousandsSeparator.dot => '.',
    ThousandsSeparator.space => ' ',
    ThousandsSeparator.apostrophe => "'",
  };
  if (thousandsChar != null) {
    text = thousandsChar == ' '
        ? text.replaceAll('\u00A0', '').replaceAll(' ', '')
        : text.replaceAll(thousandsChar, '');
  }
  if (!RegExp(r'^[+-]?\d+$').hasMatch(text)) {
    throw FormatException('Not an integer minor-unit amount', raw);
  }
  return int.parse(text);
}
