/// Pure extraction heuristics for receipt OCR text.
library;

import 'package:budgetwise/core/money/currency.dart';
import 'package:budgetwise/core/money/money_decimal.dart';

/// Every function here is total and side-effect free: given the same OCR
/// text it always returns the same result. Money stays in integer minor
/// units — [parseMinorUnits] does the exact decimal conversion, and this
/// file only strips separators and currency symbols first.
///
/// Documented assumptions (PH-first, per the feature design):
/// - Amounts: the line whose keyword is most specific wins (`grand total`
///   beats `total`); `subtotal`/`tax`/`tip`/`change`/`tendered` lines are
///   never totals; ties (two `total` lines) resolve to the LAST line,
///   since the grand total prints at the receipt's bottom.
/// - Dates: numeric `a/b/c` is day-first when `a > 12`, month-first when
///   `b > 12`, and PH-style day-first when ambiguous (`02/10/2026` is
///   10 Feb, not 2 Oct). Two-digit years are `2000 + yy`.
/// - Currency: the symbol on the total line wins; otherwise the first
///   symbol (or ISO code) anywhere in the text.
/// - Merchant: the first text line that is not noise (`official receipt`,
///   `tel:`, dates, amount-only lines).

/// Fields extracted from receipt OCR text; every field is nullable because
/// real receipts omit them (or OCR garbles them) — the user always reviews.
class ReceiptExtraction {
  /// Creates the extraction result.
  const new({this.amountMinor, this.currencyCode, this.date, this.merchant});

  /// The total amount in integer minor units, or null when no total line
  /// was found.
  final int? amountMinor;

  /// ISO 4217 currency code, or null when no symbol/code was found.
  final String? currencyCode;

  /// The receipt date (date-only, local), or null when none was found.
  final DateTime? date;

  /// Best-guess merchant name, or null when nothing plausible was found.
  final String? merchant;
}

/// Runs all extraction heuristics over [ocrText].
///
/// The amount uses the detected currency's fraction digits (2 when no
/// currency is found).
ReceiptExtraction extractReceipt(String ocrText) {
  final lines = _lines(ocrText);
  final date = extractReceiptDate(ocrText);
  final totalLine = _findTotalLine(lines);
  final currencyCode = _extractCurrency(ocrText, totalLine);
  final fractionDigits = Currencies.of(currencyCode ?? '')?.fractionDigits ?? 2;
  final amountMinor = totalLine == null
      ? null
      : _parseTotalAmount(totalLine, fractionDigits);
  final merchant = guessReceiptMerchant(ocrText);
  return ReceiptExtraction(
    amountMinor: amountMinor,
    currencyCode: currencyCode,
    date: date,
    merchant: merchant,
  );
}

/// Extracts the total amount in minor units from [ocrText], or null.
int? extractReceiptAmount(String ocrText, {int fractionDigits = 2}) {
  final totalLine = _findTotalLine(_lines(ocrText));
  if (totalLine == null) return null;
  return _parseTotalAmount(totalLine, fractionDigits);
}

/// Extracts the receipt date (date-only) from [ocrText], or null.
DateTime? extractReceiptDate(String ocrText) {
  // ISO yyyy-mm-dd first (unambiguous), then numeric a/b/c (PH day-first
  // default), then day-month-name and US month-day-name forms.
  final iso = RegExp(r'(\d{4})[/\-.](\d{1,2})[/\-.](\d{1,2})')
      .firstMatch(ocrText);
  if (iso != null) {
    final date = _validDate(
      int.parse(iso.group(1)!),
      int.parse(iso.group(2)!),
      int.parse(iso.group(3)!),
    );
    if (date != null) return date;
  }
  for (final match in RegExp(
    r'(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{2,4})',
  ).allMatches(ocrText)) {
    final a = int.parse(match.group(1)!);
    final b = int.parse(match.group(2)!);
    final year = _fullYear(int.parse(match.group(3)!));
    // PH day-first: a > 12 forces day-first, b > 12 forces month-first,
    // otherwise day-first (the PH convention).
    final day = a > 12 || b <= 12 ? a : b;
    final month = a > 12 || b <= 12 ? b : a;
    final date = _validDate(year, month, day);
    if (date != null) return date;
  }
  final named = RegExp(r'(\d{1,2})\s+([A-Za-z]{3,9})\.?\s*,?\s*(\d{2,4})')
      .firstMatch(ocrText);
  if (named != null) {
    final month = _monthNumber(named.group(2)!);
    if (month != null) {
      final date = _validDate(
        _fullYear(int.parse(named.group(3)!)),
        month,
        int.parse(named.group(1)!),
      );
      if (date != null) return date;
    }
  }
  final usNamed = RegExp(r'([A-Za-z]{3,9})\.?\s+(\d{1,2}),?\s+(\d{2,4})')
      .firstMatch(ocrText);
  if (usNamed != null) {
    final month = _monthNumber(usNamed.group(1)!);
    if (month != null) {
      final date = _validDate(
        _fullYear(int.parse(usNamed.group(3)!)),
        month,
        int.parse(usNamed.group(2)!),
      );
      if (date != null) return date;
    }
  }
  return null;
}

/// Extracts the currency ISO code from [ocrText], or null.
String? extractReceiptCurrency(String ocrText) =>
    _extractCurrency(ocrText, _findTotalLine(_lines(ocrText)));

/// Guesses the merchant name from [ocrText], or null.
String? guessReceiptMerchant(String ocrText) {
  for (final line in _lines(ocrText)) {
    final trimmed = line.trim();
    if (trimmed.length < 3) continue;
    if (!RegExp('[A-Za-z]').hasMatch(trimmed)) continue;
    final lower = trimmed.toLowerCase();
    if (_merchantNoise.any(lower.startsWith)) continue;
    if (_looksLikeDateLine(trimmed)) continue;
    if (_looksAmountOnly(trimmed)) continue;
    return trimmed;
  }
  return null;
}

/// Keyword phrases that mark a total line, longest (most specific) first.
const List<String> _totalKeywords = [
  'grand total',
  'amount due',
  'balance due',
  'total due',
  'balance',
  'amount payable',
  'net amount',
  'total amount',
  'amount charged',
  'total',
];

/// Word-boundary patterns that disqualify a line as a total.
final RegExp _excludedLinePattern = RegExp(
  r'\bsub[\s-]?total\b|\bchange\b|\btendered\b|\btip\b|\bgratuity\b'
  r'|\bvat\b|\btax\b|\bdiscount\b|\bvatable\b',
);

/// Returns the line carrying the receipt total, or null.
String? _findTotalLine(List<String> lines) {
  String? best;
  var bestLength = 0;
  for (final line in lines) {
    final lower = line.toLowerCase();
    if (_excludedLinePattern.hasMatch(lower)) continue;
    var longest = 0;
    for (final keyword in _totalKeywords) {
      if (lower.contains(keyword) && keyword.length > longest) {
        longest = keyword.length;
      }
    }
    if (longest > 0 && longest >= bestLength) {
      // Ties go to the LAST matching line: the grand total prints at the
      // receipt's bottom.
      best = line;
      bestLength = longest;
    }
  }
  return best;
}

/// The last number-like token on [line], parsed to minor units.
int? _parseTotalAmount(String line, int fractionDigits) {
  final tokens = RegExp(r'\d[\d\s.,]*\d|\d')
      .allMatches(line)
      .map((m) => m.group(0)!);
  if (tokens.isEmpty) return null;
  final normalized = _normalizeDecimal(tokens.last);
  if (normalized == null) return null;
  try {
    return parseMinorUnits(normalized, fractionDigits);
  } on FormatException {
    return null;
  }
}

/// Normalizes a raw amount token to the plain `1234.56` decimal form that
/// [parseMinorUnits] accepts: strips spaces, resolves thousands vs decimal
/// separators, converts decimal commas.
String? _normalizeDecimal(String token) {
  var cleaned = token.replaceAll(' ', '');
  if (!RegExp(r'^\d[\d.,]*$').hasMatch(cleaned)) return null;
  final hasDot = cleaned.contains('.');
  final hasComma = cleaned.contains(',');
  if (hasDot && hasComma) {
    // The later separator is the decimal one; drop the other.
    final lastDot = cleaned.lastIndexOf('.');
    final lastComma = cleaned.lastIndexOf(',');
    cleaned = lastDot > lastComma
        ? cleaned.replaceAll(',', '')
        : cleaned.replaceAll('.', '').replaceFirst(',', '.');
  } else if (hasComma) {
    final after = cleaned.substring(cleaned.lastIndexOf(',') + 1);
    cleaned = after.length == 2
        ? cleaned.replaceFirst(',', '.')
        : cleaned.replaceAll(',', '');
  }
  return cleaned;
}

/// Currency symbols mapped to ISO codes.
const Map<String, String> _currencySymbols = {
  '₱': 'PHP',
  r'$': 'USD',
  '£': 'GBP',
  '€': 'EUR',
  '₹': 'INR',
  '¥': 'JPY',
  '₩': 'KRW',
  '฿': 'THB',
  '₫': 'VND',
};

/// Currency codes recognized as standalone tokens.
final RegExp _currencyCodePattern = RegExp(
  r'\b(PHP|USD|EUR|GBP|JPY|INR|KRW|THB|VND|AUD|CAD|SGD)\b',
);

String? _extractCurrency(String ocrText, String? totalLine) {
  if (totalLine != null) {
    for (final entry in _currencySymbols.entries) {
      if (totalLine.contains(entry.key)) return entry.value;
    }
    final code = _currencyCodePattern.firstMatch(totalLine);
    if (code != null) return code.group(1);
  }
  for (final entry in _currencySymbols.entries) {
    if (ocrText.contains(entry.key)) return entry.value;
  }
  final code = _currencyCodePattern.firstMatch(ocrText);
  return code?.group(1);
}

/// Two-digit years are 2000-based (receipts are always recent).
int _fullYear(int year) => year < 100 ? 2000 + year : year;

/// Returns a valid date-only [DateTime], or null for impossible dates.
DateTime? _validDate(int year, int month, int day) {
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  final candidate = DateTime(year, month, day);
  if (candidate.year != year ||
      candidate.month != month ||
      candidate.day != day) {
    return null;
  }
  return DateTime(candidate.year, candidate.month, candidate.day);
}

const Map<String, int> _months = {
  'jan': 1,
  'january': 1,
  'feb': 2,
  'february': 2,
  'mar': 3,
  'march': 3,
  'apr': 4,
  'april': 4,
  'may': 5,
  'jun': 6,
  'june': 6,
  'jul': 7,
  'july': 7,
  'aug': 8,
  'august': 8,
  'sep': 9,
  'sept': 9,
  'september': 9,
  'oct': 10,
  'october': 10,
  'nov': 11,
  'november': 11,
  'dec': 12,
  'december': 12,
};

int? _monthNumber(String name) => _months[name.toLowerCase()];

/// Line prefixes that are receipt noise, never a merchant name.
const List<String> _merchantNoise = [
  'official receipt',
  'sales invoice',
  'receipt',
  'invoice',
  'or #',
  'order',
  'tel',
  'phone',
  'vat',
  'tin',
  'address',
  'store #',
  'branch',
];

/// True when the whole line is just a date (and optional time).
bool _looksLikeDateLine(String line) {
  final stripped = line
      .replaceAll(RegExp(r'\d{1,4}[/\-. ]\d{1,2}[/\-. ]\d{1,4}'), '')
      .replaceAll(RegExp(r'\d{1,2}:\d{2}\s*([AP]M)?', caseSensitive: false), '')
      .trim();
  return stripped.isEmpty || !RegExp('[A-Za-z]').hasMatch(stripped);
}

/// True when the line carries no letters beyond amount punctuation.
bool _looksAmountOnly(String line) {
  final stripped = line.replaceAll(RegExp(r'[\d\s.,:₱$£€₹¥₩฿₫\-/]'), '').trim();
  return stripped.isEmpty;
}

List<String> _lines(String ocrText) => ocrText.split('\n');
