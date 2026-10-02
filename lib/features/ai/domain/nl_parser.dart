/// Deterministic grammar-based natural-language transaction parser
/// (PLAN.md N3).
///
/// Parses inputs like `"coffee 4.50 at Starbucks yesterday"` into a draft
/// transaction without any network access or ML model: pure Dart, fully
/// offline. The grammar is deliberately narrow and documented below; the
/// quick-add sheet always shows the draft for user confirmation and never
/// auto-saves.
///
/// Grammar coverage:
/// * Amounts (exactly one required): plain decimals (`4.50`), thousands
///   separators in either convention (`1,250`, `1.250,00` — when both `.`
///   and `,` appear the later one is the decimal separator; a lone `,`
///   with 1–2 trailing digits is a decimal comma, otherwise thousands; a
///   lone `.` with up to 2 trailing digits is a decimal point, otherwise
///   thousands), currency symbols (`₱`, `$`, `£`, `€`, `₹`, `¥`, `₩`, `฿`,
///   `₫`) or currency words/codes (`500 pesos`, `usd 100`) before or after
///   the number, and a `k`/`K` suffix meaning ×1000 (`1.2k` = 1200). A
///   symbol beats a conflicting word (`₱500 dollars` reads as PHP). The
///   fraction digits come from the hinted currency (`Currencies.of`) and
///   default to 2 when no currency is seen. Two or more amount tokens —
///   or none — make the input unparseable (ambiguous).
/// * Dates (first match wins, in this priority order): `N days/weeks ago`,
///   `today`/`yesterday`/`tomorrow`, `last|this <weekday>`, a bare weekday
///   name, `on <Month> <day>` (the `on` is optional), `on d/m[/yyyy]`
///   (the `on` is optional). Weekday resolution: `last W` is the most
///   recent W strictly before today, `this W` is the nearest W on or after
///   today, and a bare `W` is the most recent W on or before today
///   (past-biased: expenses are usually recorded after the fact). Numeric
///   dates use the PH day-first default (`a > 12` forces day-first,
///   `b > 12` forces month-first, otherwise day-first — the same rule as
///   the receipt extractor); named month-day forms use the current year
///   as-is. An invalid date (e.g. Feb 30) fails the whole parse.
/// * Merchant: everything after the first `at`/`from`
///   (`coffee 4.50 at Starbucks` → `Starbucks`); a dangling `at`/`from`
///   with nothing after it is ignored. Without `at`/`from`, a leading
///   merchant is recognized only when the shortest leading word-run whose
///   normalized form contains a known auto-categorizer keyword exists
///   (`Starbucks coffee 4.50` → `Starbucks`; `coffee 4.50` has no
///   merchant). Original casing is preserved.
/// * Category: Task 2's `suggestKeywordCategoryName` over the merchant +
///   note text, kind-gated by the parsed type.
/// * Type: expense by default; income hints (`received`, `salary`,
///   `payroll`, `got paid`, `paid me`, `bonus`, `income`, `refund`,
///   `dividend`, `freelance`, `gift`, `reimbursement`) flip it to income.
/// * Note: whatever descriptive words remain after the date, amount,
///   income phrases, merchant, and noise words (`the`, `a`, `an`, `on`,
///   `for`, `of`, `and`, `my`, `to`, `now`, `expense`, `spent`, `spend`,
///   `bought`, `paid`, `purchase`, `payment`) are stripped.
///
/// Times (`at 5pm`) are not supported and usually surface as extra amount
/// tokens, which fail the parse deterministically.
library;

import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/money/currency.dart';
import 'package:budgetwise/core/money/money_decimal.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/ai/domain/auto_categorizer.dart';
import 'package:meta/meta.dart';

/// Which transaction type the parser detected.
enum NlTransactionType {
  /// The default: no income hint was found.
  expense,

  /// An income hint (`salary`, `received`, …) was found.
  income,
}

/// Which draft fields were explicitly present in the input text, as
/// opposed to defaulted (date → today, type → expense).
enum NlField {
  /// Always present when the parse succeeds.
  amount,

  /// A date expression was found and resolved.
  date,

  /// A merchant was found via `at`/`from` or the leading-merchant rule.
  merchant,

  /// A keyword-rule category matched.
  category,

  /// An income hint flipped the type.
  type,
}

/// A parsed natural-language transaction draft.
///
/// [amountMinor] is integer minor units, never double. [date] is
/// date-only (local midnight). [currencyCode] is the currency hint seen in
/// the text (symbol or word), if any — the sheet keeps the account's
/// currency; this is informational. [categoryName] is the Task 2
/// keyword-rule seed name, resolved to a live category id by the UI.
@immutable
class NlDraft {
  /// Creates a draft.
  const new({
    required this.amountMinor,
    required this.date,
    required this.type,
    required this.understood,
    this.currencyCode,
    this.merchant,
    this.note,
    this.categoryName,
  });

  /// Integer minor units of the single parsed amount.
  final int amountMinor;

  /// Currency code hint from the text (`₱` → `PHP`), if any.
  final String? currencyCode;

  /// Resolved date (date-only), defaulting to the reference time's date
  /// when no date words were present.
  final DateTime date;

  /// Merchant/payee guess, if any.
  final String? merchant;

  /// Leftover descriptive words, if any.
  final String? note;

  /// Parsed transaction type.
  final NlTransactionType type;

  /// Keyword-rule category seed name, if any.
  final String? categoryName;

  /// Fields explicitly present in the input.
  final Set<NlField> understood;
}

/// The result of [parseNlTransaction]: either a draft ([ok] true) or an
/// unparseable input whose [raw] text the caller should preserve for
/// manual entry.
@immutable
class NlParseResult {
  /// Creates a result; [draft] is non-null exactly when [ok] is true.
  const new({required this.ok, required this.raw, this.draft})
    : assert(ok == (draft != null), 'draft is non-null exactly when ok');

  /// Whether the input parsed into a draft.
  final bool ok;

  /// The draft, when [ok].
  final NlDraft? draft;

  /// The original input text, always preserved.
  final String raw;
}

/// Weekday names and abbreviations → [DateTime.weekday] (Monday = 1).
const Map<String, int> _weekdays = <String, int>{
  'monday': DateTime.monday,
  'mon': DateTime.monday,
  'tuesday': DateTime.tuesday,
  'tue': DateTime.tuesday,
  'tues': DateTime.tuesday,
  'wednesday': DateTime.wednesday,
  'wed': DateTime.wednesday,
  'thursday': DateTime.thursday,
  'thu': DateTime.thursday,
  'thur': DateTime.thursday,
  'thurs': DateTime.thursday,
  'friday': DateTime.friday,
  'fri': DateTime.friday,
  'saturday': DateTime.saturday,
  'sat': DateTime.saturday,
  'sunday': DateTime.sunday,
  'sun': DateTime.sunday,
};

/// Month names and abbreviations → month number.
const Map<String, int> _months = <String, int>{
  'january': 1,
  'jan': 1,
  'february': 2,
  'feb': 2,
  'march': 3,
  'mar': 3,
  'april': 4,
  'apr': 4,
  'may': 5,
  'june': 6,
  'jun': 6,
  'july': 7,
  'jul': 7,
  'august': 8,
  'aug': 8,
  'september': 9,
  'sep': 9,
  'sept': 9,
  'october': 10,
  'oct': 10,
  'november': 11,
  'nov': 11,
  'december': 12,
  'dec': 12,
};

/// Currency symbols recognized before an amount → ISO code.
const Map<String, String> _currencySymbols = <String, String>{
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

/// Currency words/codes recognized around an amount → ISO code.
const Map<String, String> _currencyWords = <String, String>{
  'peso': 'PHP',
  'pesos': 'PHP',
  'dollar': 'USD',
  'dollars': 'USD',
  'buck': 'USD',
  'bucks': 'USD',
  'euro': 'EUR',
  'euros': 'EUR',
  'pound': 'GBP',
  'pounds': 'GBP',
  'yen': 'JPY',
  'rupee': 'INR',
  'rupees': 'INR',
  'won': 'KRW',
  'baht': 'THB',
  'dong': 'VND',
  'php': 'PHP',
  'usd': 'USD',
  'eur': 'EUR',
  'gbp': 'GBP',
  'jpy': 'JPY',
  'inr': 'INR',
  'krw': 'KRW',
  'thb': 'THB',
  'vnd': 'VND',
  'aud': 'AUD',
  'cad': 'CAD',
  'sgd': 'SGD',
  'chf': 'CHF',
};

const String _currencyWordAlternation =
    'pesos?|dollars?|bucks|euros?|pounds?|yen|rupees?|won|baht|dong|'
    'php|usd|eur|gbp|jpy|inr|krw|thb|vnd|aud|cad|sgd|chf';

/// One amount token: optional currency symbol, optional leading ISO code,
/// digits with separators, an optional `k` multiplier, and an optional
/// trailing currency word/code. The lookbehind keeps `v2`-style tokens
/// from matching.
final RegExp _amountPattern = RegExp(
  '(?<![A-Za-z0-9_.])'
  r'(?:(?<sym>[₱$£€₹¥₩฿₫])\s*)?'
  r'(?:(?<curpre>php|usd|eur|gbp|jpy|inr|krw|thb|vnd|aud|cad|sgd|chf)\s+)?'
  r'(?<num>\d[\d.,]*\d|\d)'
  '(?<k>[kK])?'
  '(?:\\s*(?<cur>$_currencyWordAlternation))?'
  r'\b',
  caseSensitive: false,
);

/// Income hints: any match flips the type to income.
final RegExp _incomeHints = RegExp(
  r'\b(received|salary|payroll|got\s+paid|paid\s+me|bonus|incomes?|refunds?|'
  r'dividend|freelance|gifts?|reimbursements?)\b',
  caseSensitive: false,
);

/// Filler words stripped from the note.
final RegExp _noiseWords = RegExp(
  r'\b(the|a|an|on|for|of|and|my|to|now|got|i|expenses?|spen[dt]|bought|'
  r'paid|purchases?|payments?)\b',
  caseSensitive: false,
);

/// A dangling `at`/`from` with nothing after it.
final RegExp _danglingAtFrom = RegExp(
  r'\s*\b(at|from)\b\s*$',
  caseSensitive: false,
);

/// The merchant marker: the first `at`/`from` wins, everything after it
/// is the merchant.
final RegExp _atFrom = RegExp(r'\b(at|from)\b\s*(.+)$', caseSensitive: false);

final RegExp _daysAgo = RegExp(
  r'\b(\d{1,4})\s+days?\s+ago\b',
  caseSensitive: false,
);
final RegExp _weeksAgo = RegExp(
  r'\b(\d{1,4})\s+weeks?\s+ago\b',
  caseSensitive: false,
);
final RegExp _relativeDay = RegExp(
  r'\b(yesterday|today|tomorrow)\b',
  caseSensitive: false,
);

const String _weekdayAlternation =
    'monday|tuesday|wednesday|thursday|friday|saturday|sunday|'
    'mon|tue|tues|wed|thu|thur|thurs|fri|sat|sun';

final RegExp _lastThisWeekday = RegExp(
  '(?:\\b(last|this)\\s+($_weekdayAlternation)\\b)',
  caseSensitive: false,
);
final RegExp _bareWeekday = RegExp(
  '(?:\\b($_weekdayAlternation)\\b)',
  caseSensitive: false,
);

const String _monthAlternation =
    'january|february|march|april|may|june|july|august|september|'
    'october|november|december|'
    'jan|feb|mar|apr|jun|jul|aug|sep|sept|oct|nov|dec';

final RegExp _monthDay = RegExp(
  '(?:\\b(?:on\\s+)?($_monthAlternation)\\s+(\\d{1,2})'
  r'(?:st|nd|rd|th)?(?:,?\s+(\d{4}))?\b)',
  caseSensitive: false,
);
final RegExp _numericDate = RegExp(
  r'\b(?:on\s+)?(\d{1,2})/(\d{1,2})(?:/(\d{2,4}))?\b',
);

/// A recognized date expression was invalid (e.g. Feb 30).
class _InvalidNlDate implements Exception {
  const new(this.expression);
  final String expression;
}

/// A found date expression and the span it occupied in the working text.
class _DateHit {
  const new(this.date, this.start, this.end);
  final DateTime date;
  final int start;
  final int end;
}

/// Parses [input] into a draft transaction.
///
/// [now] is the reference clock (injectable for tests); the resolved
/// [NlDraft.date] is date-only. Returns [NlParseResult.ok] false — with
/// [NlParseResult.raw] preserved — when the input has no amount, has more
/// than one amount, is blank, or carries an invalid date.
NlParseResult parseNlTransaction(String input, {required DateTime now}) {
  final raw = input.trim();
  if (raw.isEmpty) return NlParseResult(ok: false, raw: input);
  try {
    return NlParseResult(ok: true, raw: input, draft: _parse(raw, now));
  } on _InvalidNlDate {
    return NlParseResult(ok: false, raw: input);
  } on FormatException {
    return NlParseResult(ok: false, raw: input);
  }
}

NlDraft _parse(String text, DateTime now) {
  final today = dateOnly(now);
  final understood = <NlField>{};

  // 1. Date: first match wins, in priority order; the span is removed so
  // digits inside dates never read as amounts.
  var working = text;
  var date = today;
  final hit = _extractDate(working, today);
  if (hit != null) {
    date = hit.date;
    understood.add(NlField.date);
    working = working.replaceRange(hit.start, hit.end, ' ');
  }

  // 2. Amount: exactly one token, or the input is unparseable.
  final amountMatches = _amountPattern.allMatches(working).toList();
  if (amountMatches.length != 1) {
    throw const FormatException('expected exactly one amount');
  }
  final amountMatch = amountMatches.single;
  final amountMinor = _parseAmount(amountMatch);
  understood.add(NlField.amount);
  final currencyCode = _currencyCodeOf(amountMatch);
  final before = working.substring(0, amountMatch.start);
  final after = working.substring(amountMatch.end);

  // 3. Type: income hints flip the default expense. The hints are
  // stripped before merchant/note extraction (so "got salary 500" does
  // not read "got salary" as a merchant) but the category probe in step
  // 5 still sees the original text, so "salary" keeps suggesting Salary.
  var type = NlTransactionType.expense;
  final merchantText = '$before $after';
  if (_incomeHints.hasMatch(merchantText)) {
    type = NlTransactionType.income;
    understood.add(NlField.type);
  }
  final strippedText = merchantText.replaceAll(_incomeHints, ' ');

  // 4. Merchant: explicit `at`/`from` first, then the leading-merchant
  // rule on the pre-amount segment.
  String? merchant;
  var noteSource = strippedText;
  final atFrom = _atFrom.firstMatch(strippedText);
  if (atFrom != null && atFrom.group(2)!.trim().isNotEmpty) {
    merchant = atFrom.group(2)!.trim();
    understood.add(NlField.merchant);
    noteSource = strippedText.substring(0, atFrom.start);
  } else {
    final beforeStripped = before.replaceAll(_incomeHints, ' ');
    final afterStripped = after.replaceAll(_incomeHints, ' ');
    final span = _leadingMerchantSpan(
      beforeStripped,
      kind: type == NlTransactionType.income
          ? CategoryKind.income
          : CategoryKind.expense,
    );
    if (span != null) {
      merchant = span.merchant;
      understood.add(NlField.merchant);
      noteSource = '${beforeStripped.substring(span.end)} $afterStripped';
    }
  }

  // 5. Category via Task 2's keyword rules over the original merchant +
  // note text (income hints intact), kind-gated by the parsed type.
  final kind = type == NlTransactionType.income
      ? CategoryKind.income
      : CategoryKind.expense;
  final note = _cleanNote(noteSource);
  final categoryName = suggestKeywordCategoryName(
    '$merchantText ${merchant ?? ''}',
    kind: kind,
  );
  if (categoryName != null) understood.add(NlField.category);

  return NlDraft(
    amountMinor: amountMinor,
    date: date,
    type: type,
    understood: Set.unmodifiable(understood),
    currencyCode: currencyCode,
    merchant: merchant,
    note: note,
    categoryName: categoryName,
  );
}

/// Extracts the first date expression in priority order, or null when the
/// text has none. Throws [_InvalidNlDate] for a recognized but impossible
/// date.
_DateHit? _extractDate(String text, DateTime today) {
  RegExpMatch? match;

  DateTime dayOffset(int days) => addDays(today, days);

  match = _daysAgo.firstMatch(text);
  if (match != null) {
    final days = int.parse(match.group(1)!);
    return _DateHit(dayOffset(-days), match.start, match.end);
  }
  match = _weeksAgo.firstMatch(text);
  if (match != null) {
    final weeks = int.parse(match.group(1)!);
    return _DateHit(dayOffset(-7 * weeks), match.start, match.end);
  }
  match = _relativeDay.firstMatch(text);
  if (match != null) {
    final word = match.group(1)!.toLowerCase();
    final offset = word == 'yesterday' ? -1 : (word == 'tomorrow' ? 1 : 0);
    return _DateHit(dayOffset(offset), match.start, match.end);
  }
  match = _lastThisWeekday.firstMatch(text);
  if (match != null) {
    final which = match.group(1)!.toLowerCase();
    final weekday = _weekdays[match.group(2)!.toLowerCase()]!;
    late final int resolved;
    if (which == 'last') {
      var back = (today.weekday - weekday) % 7;
      if (back == 0) back = 7; // strictly before today
      resolved = -back;
    } else {
      resolved = (weekday - today.weekday) % 7; // on or after today
    }
    return _DateHit(dayOffset(resolved), match.start, match.end);
  }
  match = _bareWeekday.firstMatch(text);
  if (match != null) {
    final weekday = _weekdays[match.group(1)!.toLowerCase()]!;
    final back = (today.weekday - weekday) % 7; // on or before today
    return _DateHit(dayOffset(-back), match.start, match.end);
  }
  match = _monthDay.firstMatch(text);
  if (match != null) {
    final month = _months[match.group(1)!.toLowerCase()]!;
    final day = int.parse(match.group(2)!);
    final yearGroup = match.group(3);
    final year = yearGroup == null ? today.year : int.parse(yearGroup);
    return _DateHit(
      _validDate(year, month, day, match.group(0)!),
      match.start,
      match.end,
    );
  }
  match = _numericDate.firstMatch(text);
  if (match != null) {
    final a = int.parse(match.group(1)!);
    final b = int.parse(match.group(2)!);
    // PH day-first default, mirroring the receipt extractor: a > 12
    // forces day-first, b > 12 forces month-first, else day-first.
    final dayFirst = a > 12 || b <= 12;
    final day = dayFirst ? a : b;
    final month = dayFirst ? b : a;
    final yearGroup = match.group(3);
    final year = yearGroup == null
        ? today.year
        : (yearGroup.length == 2
              ? 2000 + int.parse(yearGroup)
              : int.parse(yearGroup));
    return _DateHit(
      _validDate(year, month, day, match.group(0)!),
      match.start,
      match.end,
    );
  }
  return null;
}

/// Validates a calendar date, throwing [_InvalidNlDate] when impossible.
DateTime _validDate(int year, int month, int day, String expression) {
  if (month < 1 || month > 12 || day < 1 || day > daysInMonth(year, month)) {
    throw _InvalidNlDate(expression);
  }
  return DateTime(year, month, day);
}

/// Parses one amount match into integer minor units (never double).
int _parseAmount(RegExpMatch match) {
  final code = _currencyCodeOf(match);
  final fractionDigits = Currencies.of(code ?? '')?.fractionDigits ?? 2;
  final resolved = _resolveSeparators(match.namedGroup('num')!);
  var minor = parseMinorUnits(resolved, fractionDigits);
  if (match.namedGroup('k') case final k? when k.isNotEmpty) {
    final scaled = BigInt.from(minor) * BigInt.from(1000);
    if (scaled.bitLength > 62) {
      throw const FormatException('amount out of range');
    }
    minor = scaled.toInt();
  }
  return minor;
}

/// The currency hint of an amount match: the symbol wins over a
/// conflicting word; a leading code beats a trailing word.
String? _currencyCodeOf(RegExpMatch match) {
  final sym = match.namedGroup('sym');
  if (sym != null && sym.isNotEmpty) return _currencySymbols[sym];
  final pre = match.namedGroup('curpre');
  final post = match.namedGroup('cur');
  final preCode = pre == null || pre.isEmpty
      ? null
      : _currencyWords[pre.toLowerCase()];
  final postCode = post == null || post.isEmpty
      ? null
      : _currencyWords[post.toLowerCase()];
  return preCode ?? postCode;
}

/// Resolves thousands vs decimal separators into the plain `1234.56` form
/// [parseMinorUnits] accepts: when both appear the later one is decimal; a
/// lone `,` with 1–2 trailing digits (or a lone `.` with up to 2) is
/// decimal, otherwise thousands.
String _resolveSeparators(String num) {
  final hasDot = num.contains('.');
  final hasComma = num.contains(',');
  if (hasDot && hasComma) {
    return num.lastIndexOf('.') > num.lastIndexOf(',')
        ? num.replaceAll(',', '')
        : num.replaceAll('.', '').replaceFirst(',', '.');
  }
  if (hasComma) {
    final after = num.substring(num.lastIndexOf(',') + 1);
    return after.length <= 2
        ? num.replaceFirst(',', '.')
        : num.replaceAll(',', '');
  }
  if (hasDot) {
    final after = num.substring(num.lastIndexOf('.') + 1);
    return after.length <= 2 ? num : num.replaceAll('.', '');
  }
  return num;
}

/// The leading-merchant rule: the shortest leading word-run of [before]
/// whose normalized form contains a known auto-categorizer keyword, plus
/// the end offset of that run in [before]. Null when no leading words
/// form a known merchant.
({String merchant, int end})? _leadingMerchantSpan(
  String before, {
  required CategoryKind kind,
}) {
  final wordMatches = RegExp(r'\S+').allMatches(before).toList();
  for (var count = 1; count <= wordMatches.length; count++) {
    final span = wordMatches.take(count).toList();
    final candidate = span.map((m) => m.group(0)!).join(' ');
    if (suggestKeywordCategoryName(candidate, kind: kind) != null) {
      return (merchant: candidate, end: span.last.end);
    }
  }
  return null;
}

/// Strips income phrases, dangling `at`/`from`, and noise words from the
/// remaining text; null when nothing descriptive is left.
String? _cleanNote(String source) {
  var cleaned = source.replaceAll(_incomeHints, ' ');
  cleaned = cleaned.replaceAll(_danglingAtFrom, ' ');
  cleaned = cleaned.replaceAll(_noiseWords, ' ');
  cleaned = cleaned.replaceAll(RegExp(r'\s+'), ' ').trim();
  cleaned = cleaned.replaceAll(RegExp(r'^[.,;:!?\-–—\s]+'), '');
  cleaned = cleaned.replaceAll(RegExp(r'[.,;:!?\-–—\s]+$'), '');
  return cleaned.isEmpty ? null : cleaned;
}
