import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/features/import_export/domain/import_amounts.dart';
import 'package:budgetwise/features/import_export/domain/import_config.dart';
import 'package:budgetwise/features/import_export/domain/import_dates.dart';
import 'package:meta/meta.dart';

/// Maps one raw CSV row to an [ImportedDraft] (or per-row errors).
///
/// Pure Dart — no Flutter imports. The import service calls
/// this for every data row, then resolves account/category names and
/// detects duplicates.

/// A successfully mapped row, before account/category name resolution.
@immutable
class ImportedDraft {
  /// Creates the draft.
  const new({
    required this.date,
    required this.type,
    required this.amountMinor,
    this.payee,
    this.note,
    this.categoryName,
    this.accountName,
  });

  /// Transaction date (date-only).
  final DateTime date;

  /// Expense or income (transfers are not importable).
  final TransactionType type;

  /// Non-negative amount in minor units of the target account's currency.
  final int amountMinor;

  /// Payee/description text, null when the column is blank or unmapped.
  final String? payee;

  /// Note text, null when the column is blank or unmapped.
  final String? note;

  /// Raw category name from the file, resolved by the service.
  final String? categoryName;

  /// Raw account name from the file (overrides the target account),
  /// resolved by the service.
  final String? accountName;
}

/// Machine-readable per-row problems (UI-localized with the row number).
enum ImportRowError {
  /// Date cell is blank.
  emptyDate,

  /// Date cell does not match the configured format.
  invalidDate,

  /// Amount cell(s) are blank.
  emptyAmount,

  /// Amount cell is not a number.
  invalidAmount,

  /// Amount is zero (a zero-money transaction is meaningless).
  zeroAmount,

  /// Negative amount under the "always positive" convention.
  negativeAmount,

  /// Both debit and credit cells hold non-zero amounts.
  ambiguousAmount,

  /// Type cell is blank (type-from-column).
  emptyType,

  /// Type cell value has no expense/income mapping.
  unmappedType,

  /// Type value maps to a transfer — transfers are not importable.
  transferNotSupported,

  /// Account cell names an account that does not exist.
  unknownAccount,
}

/// Machine-readable per-row warnings (UI-localized).
enum ImportRowWarning {
  /// Category cell names an unknown category — the row imports
  /// uncategorized.
  unknownCategory,
}

/// One mapped row: either a [draft] or [errors] (never both), plus
/// warnings. Fully blank rows are marked [isBlank] and skipped silently.
@immutable
class ImportedRow {
  /// Creates the mapped row.
  const new({
    required this.sourceIndex,
    this.draft,
    this.errors = const [],
    this.warnings = const [],
    this.unknownCategoryName,
    this.isBlank = false,
  });

  /// 0-based index among the file's data rows (header excluded).
  final int sourceIndex;

  /// The mapped draft; null when [errors] is non-empty or [isBlank].
  final ImportedDraft? draft;

  /// Problems that exclude the row from import (skippable).
  final List<ImportRowError> errors;

  /// Non-blocking notices.
  final List<ImportRowWarning> warnings;

  /// The unknown category name when [warnings] contains
  /// [ImportRowWarning.unknownCategory].
  final String? unknownCategoryName;

  /// True when every cell is blank — skipped silently, not an error.
  final bool isBlank;

  /// True when the row cannot be imported.
  bool get hasErrors => errors.isNotEmpty;
}

/// Maps [cells] (one data row) to an [ImportedRow] using [config].
///
/// [currencyCode] is the target account's currency — amounts parse into
/// its minor units. [sourceIndex] is the 0-based index among the file's
/// data rows (header excluded). Column indexes beyond [cells] read as
/// blank.
ImportedRow mapImportRow({
  required List<String> cells,
  required ImportConfig config,
  required String currencyCode,
  required int sourceIndex,
}) {
  // sourceIndex is filled in by the caller (the service).
  String cell(int? index) {
    if (index == null || index < 0 || index >= cells.length) return '';
    return cells[index].trim();
  }

  if (cells.every((c) => c.trim().isEmpty)) {
    return ImportedRow(sourceIndex: sourceIndex, isBlank: true);
  }

  final errors = <ImportRowError>[];

  // Date (required).
  DateTime? date;
  final dateRaw = cell(config.dateColumn);
  if (dateRaw.isEmpty) {
    errors.add(ImportRowError.emptyDate);
  } else {
    try {
      date = parseImportDate(dateRaw, config.dateFormatPattern);
    } on FormatException {
      errors.add(ImportRowError.invalidDate);
    }
  }

  // Amount + type per sign convention.
  var amountMinor = 0;
  var type = config.fixedType;
  var amountOk = false;

  int parseDecimal(String raw) => parseImportAmount(
    raw,
    decimalSeparator: config.decimalSeparator,
    thousandsSeparator: config.thousandsSeparator,
    currencyCode: currencyCode,
  );
  int parseMinor(String raw) =>
      parseImportMinorUnits(raw, thousandsSeparator: config.thousandsSeparator);
  int parseAmount(String raw) => config.amountMode == AmountColumnMode.decimal
      ? parseDecimal(raw)
      : parseMinor(raw);

  switch (config.signConvention) {
    case SignConvention.signed:
      final raw = cell(config.amountColumn);
      if (raw.isEmpty) {
        errors.add(ImportRowError.emptyAmount);
      } else {
        try {
          final parsed = parseAmount(raw);
          if (parsed == 0) {
            errors.add(ImportRowError.zeroAmount);
          } else {
            amountMinor = parsed.abs();
            type = parsed < 0
                ? TransactionType.expense
                : TransactionType.income;
            amountOk = true;
          }
        } on FormatException {
          errors.add(ImportRowError.invalidAmount);
        }
      }
    case SignConvention.debitCredit:
      // A zero in the non-applicable column is common in bank exports,
      // so blank and zero both mean "no amount in this column".
      int? debit;
      int? credit;
      final debitRaw = cell(config.debitColumn);
      final creditRaw = cell(config.creditColumn);
      try {
        if (debitRaw.isNotEmpty) debit = parseAmount(debitRaw);
        if (creditRaw.isNotEmpty) credit = parseAmount(creditRaw);
      } on FormatException {
        errors.add(ImportRowError.invalidAmount);
      }
      if (errors.isEmpty) {
        final hasDebit = debit != null && debit != 0;
        final hasCredit = credit != null && credit != 0;
        if (!hasDebit && !hasCredit) {
          errors.add(ImportRowError.emptyAmount);
        } else if (hasDebit && hasCredit) {
          errors.add(ImportRowError.ambiguousAmount);
        } else {
          amountMinor = (hasDebit ? debit : credit!).abs();
          type = hasDebit ? TransactionType.expense : TransactionType.income;
          amountOk = true;
        }
      }
    case SignConvention.positive:
      final raw = cell(config.amountColumn);
      if (raw.isEmpty) {
        errors.add(ImportRowError.emptyAmount);
      } else {
        try {
          final parsed = parseAmount(raw);
          if (parsed == 0) {
            errors.add(ImportRowError.zeroAmount);
          } else if (parsed < 0) {
            errors.add(ImportRowError.negativeAmount);
          } else {
            amountMinor = parsed;
            amountOk = true;
          }
        } on FormatException {
          errors.add(ImportRowError.invalidAmount);
        }
      }
      if (amountOk) {
        switch (config.typeSource) {
          case ImportTypeSource.fixed:
            type = config.fixedType;
          case ImportTypeSource.column:
            final value = cell(config.typeColumn);
            if (value.isEmpty) {
              errors.add(ImportRowError.emptyType);
            } else {
              final mapped = config.typeValueMap[value];
              if (mapped == null) {
                errors.add(ImportRowError.unmappedType);
              } else if (mapped == TransactionType.transfer) {
                errors.add(ImportRowError.transferNotSupported);
              } else {
                type = mapped;
              }
            }
        }
        if (errors.isNotEmpty) amountOk = false;
      }
  }

  String? orNull(String value) => value.isEmpty ? null : value;
  final draft = errors.isEmpty && amountOk && date != null
      ? ImportedDraft(
          date: date,
          type: type,
          amountMinor: amountMinor,
          payee: orNull(cell(config.payeeColumn)),
          note: orNull(cell(config.noteColumn)),
          categoryName: orNull(cell(config.categoryColumn)),
          accountName: orNull(cell(config.accountColumn)),
        )
      : null;

  return ImportedRow(sourceIndex: sourceIndex, draft: draft, errors: errors);
}
