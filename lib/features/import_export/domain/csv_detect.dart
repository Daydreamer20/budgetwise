// Delimiter auto-detection for CSV-like files.
//
// Counts each candidate delimiter's occurrences outside quoted regions
// over the first few non-empty lines and picks the best candidate.
// A `""` inside a quoted region is an escaped quote, not a region
// boundary, so delimiters inside quoted fields never count.
//
// Pure Dart — no Flutter imports.

/// The delimiters the importer can split on.
enum CsvDelimiter {
  /// `,`
  comma,

  /// `;`
  semicolon,

  /// `\t`
  tab,
}

/// The raw delimiter character for [delimiter].
String delimiterChar(CsvDelimiter delimiter) => switch (delimiter) {
  CsvDelimiter.comma => ',',
  CsvDelimiter.semicolon => ';',
  CsvDelimiter.tab => '\t',
};

/// Detects the field delimiter from the first [maxLines] non-empty lines
/// of [text].
///
/// Scoring: total occurrences across the sampled lines wins; ties break
/// toward the candidate whose per-line counts are most consistent (a real
/// delimiter appears the same number of times on every row), then toward
/// [CsvDelimiter.comma], [CsvDelimiter.semicolon], [CsvDelimiter.tab].
/// Returns [CsvDelimiter.comma] when no candidate occurs at all.
CsvDelimiter detectDelimiter(String text, {int maxLines = 5}) {
  final lines = text
      .split('\n')
      .where((line) => line.trim().isNotEmpty)
      .toList();
  final sample = lines.take(maxLines).toList();
  if (sample.isEmpty) return CsvDelimiter.comma;

  var best = CsvDelimiter.comma;
  var bestTotal = -1;
  var bestConsistent = false;
  for (final candidate in CsvDelimiter.values) {
    final char = delimiterChar(candidate);
    final counts = [for (final line in sample) _countOutsideQuotes(line, char)];
    final total = counts.fold(0, (a, b) => a + b);
    if (total == 0) continue;
    final consistent = counts.toSet().length == 1;
    final better =
        total > bestTotal ||
        (total == bestTotal && consistent && !bestConsistent);
    if (better) {
      best = candidate;
      bestTotal = total;
      bestConsistent = consistent;
    }
  }
  return best;
}

/// Counts occurrences of [char] in [line] that are not inside a quoted
/// region. Doubled quotes (`""`) are escaped quotes and do not toggle
/// the region.
int _countOutsideQuotes(String line, String char) {
  var count = 0;
  var inQuotes = false;
  var i = 0;
  while (i < line.length) {
    final c = line[i];
    if (c == '"') {
      if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
        i += 2;
        continue;
      }
      inQuotes = !inQuotes;
      i++;
      continue;
    }
    if (!inQuotes && c == char) count++;
    i++;
  }
  return count;
}
