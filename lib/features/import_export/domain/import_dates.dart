import 'package:intl/intl.dart';

/// Strict date parsing for CSV import columns.
///
/// intl's [DateFormat.parse] is dangerously lenient for an importer —
/// month 13 silently rolls into the next year and separator mismatches
/// are ignored (verified by probe: `dd/MM/yyyy` parses `'13/45/2026'`
/// as `2029-09-13`). After parsing we therefore verify every date
/// component against the input's own digits: the parsed year, month,
/// and day must each appear among the input's numeric runs (compared as
/// integers, so padding is irrelevant). Two-digit years match on
/// `year % 100`.
///
/// An optional trailing time component (`HH:mm` or `HH:mm:ss`,
/// separated by a space or `T`) is stripped before parsing — bank
/// exports commonly include one.
///
/// Returns the date-only local [DateTime]. Throws [FormatException]
/// when the text does not match [pattern].
///
/// Pure Dart — no Flutter imports.
DateTime parseImportDate(String raw, String pattern) {
  final candidate = _stripTrailingTime(raw.trim());
  if (candidate.isEmpty) {
    throw FormatException('Empty date', raw);
  }
  final parsed = DateFormat(pattern).parse(candidate);
  final inputInts = RegExp(r'\d+')
      .allMatches(candidate)
      .map((m) => int.parse(m.group(0)!))
      .toSet();
  final twoDigitYear = RegExp(r'(^|[^y])yy([^y]|$)').hasMatch(pattern);
  final yearOk = twoDigitYear
      ? inputInts.contains(parsed.year % 100)
      : inputInts.contains(parsed.year);
  if (!yearOk ||
      !inputInts.contains(parsed.month) ||
      !inputInts.contains(parsed.day)) {
    throw FormatException(
      'Date "$raw" does not match the format "$pattern"',
      raw,
    );
  }
  return DateTime(parsed.year, parsed.month, parsed.day);
}

/// Removes an optional trailing `HH:mm[:ss]` time component.
String _stripTrailingTime(String text) {
  final match = RegExp(r'^(.*?)(?:[T ]\d{1,2}:\d{2}(?::\d{2})?)?$')
      .firstMatch(text);
  return match?.group(1)?.trim() ?? text;
}

/// Date-format presets offered by the import wizard, plus the custom
/// pattern field. All presets are numeric (no month names).
class ImportDateFormats {
  /// `2026-10-01`
  static const iso = 'yyyy-MM-dd';

  /// `10/01/2026`
  static const us = 'MM/dd/yyyy';

  /// `01/10/2026`
  static const european = 'dd/MM/yyyy';

  /// `01.10.2026`
  static const german = 'dd.MM.yyyy';

  /// `2026/10/01`
  static const isoSlashed = 'yyyy/MM/dd';

  /// `01-10-2026`
  static const europeanDashed = 'dd-MM-yyyy';

  /// All presets in UI order.
  static const List<String> presets = [
    iso,
    us,
    european,
    german,
    isoSlashed,
    europeanDashed,
  ];
}
