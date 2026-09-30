/// Exact decimal ↔ minor-units conversion, without `double`.
///
/// Both directions use plain integer arithmetic so user-typed decimals
/// (transfer fees, exchange-rate previews) never lose precision.
library;

/// Parses a user-typed decimal amount into integer minor units.
///
/// [text] may contain surrounding whitespace and an optional leading `+`.
/// Exactly [fractionDigits] fraction digits are assumed; fewer typed digits
/// are right-padded with zeros, more digits throw [FormatException].
/// Negative amounts and anything else that is not a non-negative decimal
/// throw [FormatException].
///
/// Examples with `fractionDigits: 2`: `'2.50'` → `250`, `'3'` → `300`.
int parseMinorUnits(String text, int fractionDigits) {
  final cleaned = text.trim();
  final match = RegExp(r'^\+?(\d+)(?:\.(\d+))?$').firstMatch(cleaned);
  if (match == null || fractionDigits < 0) {
    throw FormatException('Invalid amount', text);
  }
  final intPart = match.group(1)!;
  final fracPart = match.group(2) ?? '';
  if (fracPart.length > fractionDigits) {
    throw FormatException('Too many fraction digits', text);
  }
  final padded = fracPart.padRight(fractionDigits, '0');
  final factor = BigInt.from(10).pow(fractionDigits);
  final result =
      BigInt.parse(intPart) * factor +
      BigInt.parse(padded.isEmpty ? '0' : padded);
  return result.toInt();
}

/// Formats integer minor units as a plain decimal string.
///
/// The inverse of [parseMinorUnits]: `250` with 2 fraction digits → `'2.50'`,
/// `100` with 0 fraction digits → `'100'`. No grouping separators, no
/// currency symbol — suitable for prefilling editable fields.
String formatMinorUnits(int minorUnits, int fractionDigits) {
  if (fractionDigits < 0) {
    throw ArgumentError.value(
      fractionDigits,
      'fractionDigits',
      'must be non-negative',
    );
  }
  final sign = minorUnits < 0 ? '-' : '';
  var rest = minorUnits.abs();
  if (fractionDigits == 0) return '$sign$rest';
  final factor = _intPow10(fractionDigits);
  final intPart = rest ~/ factor;
  rest = rest % factor;
  return '$sign$intPart.${rest.toString().padLeft(fractionDigits, '0')}';
}

int _intPow10(int exponent) {
  var result = 1;
  for (var i = 0; i < exponent; i++) {
    result *= 10;
  }
  return result;
}
