import 'package:budgetwise/core/database/app_database.dart';

/// Builds the CSV export of filtered transaction rows (PLAN.md K2).
///
/// Columns: `id,date,type,amount_minor,currency,account,category,payee,note`.
///
/// - `date` is the ISO calendar date (`yyyy-MM-dd`) of `occurredAt`.
/// - `amount_minor` is the exact integer minor-unit amount (see
///   DECISIONS.md for why minor units, not formatted majors).
/// - `account` is the account's display name (the row id when the name
///   is unknown, e.g. a deleted account); `category` is the category's
///   display name (empty when uncategorized or unknown); `payee`/`note`
///   are empty when unset.
/// - Rows sort ascending by date, then id, so the file reads
///   chronologically and the order is deterministic.
/// - Fields follow RFC 4180 escaping: a field containing a comma, quote,
///   or line break is wrapped in double quotes and internal quotes are
///   doubled. Lines end with `\n`.
///
/// Pure Dart — no Flutter imports, unit-testable.
String buildTransactionCsv({
  required List<Transaction> rows,
  required Map<String, String> accountNames,
  required Map<String, String> categoryNames,
}) {
  final sorted = rows.toList()
    ..sort((a, b) {
      final byDate = a.occurredAt.compareTo(b.occurredAt);
      return byDate != 0 ? byDate : a.id.compareTo(b.id);
    });
  final buffer = StringBuffer()
    ..writeln('id,date,type,amount_minor,currency,account,category,payee,note');
  for (final row in sorted) {
    buffer.writeln(
      [
        _escape(row.id),
        _escape(_isoDate(row.occurredAt)),
        _escape(row.type.name),
        row.amountMinor.toString(),
        _escape(row.currencyCode),
        _escape(accountNames[row.accountId] ?? row.accountId),
        _escape(
          row.categoryId == null ? '' : categoryNames[row.categoryId] ?? '',
        ),
        _escape(row.payee ?? ''),
        _escape(row.note ?? ''),
      ].join(','),
    );
  }
  return buffer.toString();
}

/// Formats [day] as `yyyy-MM-dd` with manual padding (exact, no intl).
String _isoDate(DateTime day) {
  final y = day.year.toString().padLeft(4, '0');
  final m = day.month.toString().padLeft(2, '0');
  final d = day.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// RFC 4180 field escaping.
String _escape(String value) {
  if (value.contains(',') ||
      value.contains('"') ||
      value.contains('\n') ||
      value.contains('\r')) {
    return '"${value.replaceAll('"', '""')}"';
  }
  return value;
}
