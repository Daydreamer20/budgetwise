import 'package:budgetwise/core/money/currency.dart';
import 'package:meta/meta.dart';

/// An immutable amount of money in a specific currency.
///
/// The amount is stored as integer **minor units** (e.g. cents) plus an
/// ISO 4217 [currencyCode]. It is never a `double`: integer arithmetic is
/// exact, so rounding bugs are impossible by construction.
///
/// Arithmetic is only defined between amounts in the same currency;
/// mixing currencies throws [ArgumentError]. Currency conversion is an
/// explicit, rate-based operation that lives outside this type.
@immutable
class Money {
  /// Creates a [Money] from integer [minorUnits] and an ISO 4217
  /// [currencyCode] (e.g. `1050, 'USD'` for $10.50).
  ///
  /// The [currencyCode] should be a code known to [Currencies]; this is a
  /// documented invariant rather than a checked one so the constructor
  /// can stay `const`.
  const new({required this.minorUnits, required this.currencyCode});

  /// Creates a zero amount in [currencyCode].
  factory zero(String currencyCode) =>
      Money(minorUnits: 0, currencyCode: currencyCode);

  /// Parses a decimal [majorUnits] string (e.g. `'10.50'`) into minor units.
  ///
  /// The string is parsed digit-by-digit — never through `double` — and
  /// rounded half-up to the currency's fraction digits. Throws
  /// [ArgumentError] for an unknown [currencyCode] and [FormatException]
  /// for a malformed amount.
  factory fromMajorUnits(String majorUnits, String currencyCode) {
    final currency = Currencies.of(currencyCode);
    if (currency == null) {
      throw ArgumentError.value(
        currencyCode,
        'currencyCode',
        'Unsupported ISO 4217 currency code',
      );
    }
    final digits = currency.fractionDigits;

    var text = majorUnits.trim();
    if (text.isEmpty) {
      throw FormatException('Empty amount', majorUnits);
    }
    var negative = false;
    if (text.startsWith('-')) {
      negative = true;
      text = text.substring(1);
    } else if (text.startsWith('+')) {
      text = text.substring(1);
    }

    final parts = text.split('.');
    if (parts.length > 2 ||
        text.replaceAll('.', '').isEmpty ||
        parts.any((p) => p.contains(RegExp(r'\D')))) {
      throw FormatException('Invalid amount', majorUnits);
    }

    var major = parts[0].isEmpty ? 0 : int.parse(parts[0]);
    var minor = 0;
    if (parts.length == 2) {
      final frac = parts[1];
      if (frac.length > digits) {
        final kept = frac.substring(0, digits);
        minor = kept.isEmpty ? 0 : int.parse(kept);
        if (_roundUp(frac.substring(digits))) {
          minor += 1;
        }
      } else {
        minor = frac.isEmpty ? 0 : int.parse(frac.padRight(digits, '0'));
      }
      final base = _pow10(digits);
      if (minor >= base) {
        major += 1;
        minor -= base;
      }
    }

    var total = major * _pow10(digits) + minor;
    if (negative) total = -total;
    return Money(minorUnits: total, currencyCode: currencyCode);
  }

  /// Amount in minor units. May be negative.
  final int minorUnits;

  /// ISO 4217 currency code, e.g. `'USD'`.
  final String currencyCode;

  /// Whether the amount is exactly zero.
  bool get isZero => minorUnits == 0;

  /// Whether the amount is negative.
  bool get isNegative => minorUnits < 0;

  /// Whether the amount is positive.
  bool get isPositive => minorUnits > 0;

  /// The absolute value.
  Money abs() =>
      Money(minorUnits: minorUnits.abs(), currencyCode: currencyCode);

  /// Renders the amount in major units, e.g. `'10.50'` or `'-3.25'`.
  ///
  /// Canonical (non-localized) representation, suitable for logs, tests,
  /// and machine-readable interchange.
  String toMajorUnitsString() {
    final digits = Currencies.of(currencyCode)?.fractionDigits ?? 2;
    final negative = minorUnits < 0;
    final units = minorUnits.abs();
    final sign = negative ? '-' : '';
    if (digits == 0) return '$sign$units';
    final divisor = _pow10(digits);
    final major = units ~/ divisor;
    final minor = (units % divisor).toString().padLeft(digits, '0');
    return '$sign$major.$minor';
  }

  void _checkCurrency(Money other) {
    if (other.currencyCode != currencyCode) {
      throw ArgumentError(
        'Currency mismatch: $currencyCode vs ${other.currencyCode}',
      );
    }
  }

  /// Adds two amounts in the same currency.
  Money operator +(Money other) {
    _checkCurrency(other);
    return Money(
      minorUnits: minorUnits + other.minorUnits,
      currencyCode: currencyCode,
    );
  }

  /// Subtracts two amounts in the same currency.
  Money operator -(Money other) {
    _checkCurrency(other);
    return Money(
      minorUnits: minorUnits - other.minorUnits,
      currencyCode: currencyCode,
    );
  }

  /// Negates the amount.
  Money operator -() =>
      Money(minorUnits: -minorUnits, currencyCode: currencyCode);

  /// Scales the amount by an integer [factor].
  Money operator *(int factor) =>
      Money(minorUnits: minorUnits * factor, currencyCode: currencyCode);

  /// Compares two amounts in the same currency.
  int compareTo(Money other) {
    _checkCurrency(other);
    return minorUnits.compareTo(other.minorUnits);
  }

  /// Whether this amount is less than [other] (same currency).
  bool operator <(Money other) => compareTo(other) < 0;

  /// Whether this amount is greater than [other] (same currency).
  bool operator >(Money other) => compareTo(other) > 0;

  /// Whether this amount is less than or equal to [other] (same currency).
  bool operator <=(Money other) => compareTo(other) <= 0;

  /// Whether this amount is greater than or equal to [other] (same currency).
  bool operator >=(Money other) => compareTo(other) >= 0;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Money &&
          other.minorUnits == minorUnits &&
          other.currencyCode == currencyCode;

  @override
  int get hashCode => Object.hash(minorUnits, currencyCode);

  @override
  String toString() => '$currencyCode ${toMajorUnitsString()}';
}

/// 10^`n` as an int.
int _pow10(int n) {
  var result = 1;
  for (var i = 0; i < n; i++) {
    result *= 10;
  }
  return result;
}

/// Whether the dropped fraction digits round the kept part up.
///
/// Round half-up: a leading digit above '5' always rounds up, below '5'
/// never does, and exactly '5' (half) rounds up.
bool _roundUp(String dropped) {
  if (dropped.isEmpty) return false;
  final first = dropped.codeUnitAt(0);
  if (first == 0x35) return true; // exactly half -> up
  return first > 0x35;
}
