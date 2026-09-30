/// Validation helpers for cross-currency transfers (pure Dart).
///
/// The conversion itself lives in
/// `AccountBalance.convertMinorUnits` (exact BigInt rational arithmetic,
/// round half-up); this file only decides whether a user-typed rate string
/// is acceptable.
library;

/// Returns true when [rate] is a positive decimal number usable as an
/// exchange rate: destination minor units per source minor unit.
///
/// Accepts the same grammar as `AccountBalance.convertMinorUnits`
/// (`'58.5'`, `'0.017'`, `'2'`) but additionally requires the value to be
/// greater than zero — a zero rate would silently swallow the transfer.
bool isValidExchangeRate(String rate) {
  final text = rate.trim();
  if (!RegExp(r'^\d+(\.\d+)?$').hasMatch(text)) return false;
  return RegExp('[1-9]').hasMatch(text);
}
