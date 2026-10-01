import 'package:csv/csv.dart';

/// Thrown when the CSV structure itself cannot be parsed.
class ImportParseException implements Exception {
  /// Creates the exception.
  const new(this.message);

  /// Human-readable (developer-facing) description.
  final String message;

  @override
  String toString() => 'ImportParseException: $message';
}

/// Parses CSV [text] into rows of raw field strings.
///
/// Uses the `csv` package's [CsvDecoder] — RFC 4180 quoting, doubled
/// quotes, and multi-line quoted fields are handled there — with number
/// auto-parsing disabled, so every cell stays a [String] and no precision
/// is lost before the import's own exact amount parsing runs.
///
/// [text] is expected to have normalized `\n` line endings (see
/// `decodeImportBytes`); [fieldDelimiter] is the single-character
/// delimiter (see `detectDelimiter`). Empty lines are skipped. Throws
/// [ImportParseException] on a structural failure.
///
/// Pure Dart — no Flutter imports.
List<List<String>> parseCsvRows(String text, {required String fieldDelimiter}) {
  if (fieldDelimiter.length != 1) {
    throw ImportParseException(
      'Delimiter must be a single character, got "$fieldDelimiter".',
    );
  }
  late final List<List<dynamic>> rows;
  try {
    rows = CsvDecoder(fieldDelimiter: fieldDelimiter).convert(text);
  } on Exception catch (e) {
    throw ImportParseException('Could not parse the file: $e');
  }
  return [
    for (final row in rows) [for (final cell in row) cell.toString()],
  ];
}
