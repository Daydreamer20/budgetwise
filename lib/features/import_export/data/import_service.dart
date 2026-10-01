import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/import_export/domain/duplicate_hash.dart';
import 'package:budgetwise/features/import_export/domain/import_config.dart';
import 'package:budgetwise/features/import_export/domain/import_row.dart';
import 'package:meta/meta.dart';

/// Thrown when the import configuration (or target account) is invalid.
///
/// Dedicated exception type (never [ArgumentError]).
class ImportValidationException implements Exception {
  /// Creates the exception.
  const new(this.errors);

  /// The machine-readable problems (UI-localized).
  final List<ImportConfigError> errors;

  @override
  String toString() => 'ImportValidationException: $errors';
}

/// One mapped row enriched with resolved ids and duplicate flags.
@immutable
class PreviewRow {
  /// Creates the preview row.
  const new({
    required this.row,
    required this.accountId,
    required this.contentHash,
    this.categoryId,
    this.duplicateOfExisting = false,
    this.duplicateWithinFile = false,
  });

  /// The mapped row (draft or errors).
  final ImportedRow row;

  /// Resolved account id (target account or per-row override).
  final String accountId;

  /// Resolved category id; null = uncategorized.
  final String? categoryId;

  /// Duplicate-detection hash of (date, amount, account, payee, note).
  final String contentHash;

  /// True when an identical transaction already exists in the database.
  final bool duplicateOfExisting;

  /// True when an identical row appears earlier in the same file.
  final bool duplicateWithinFile;

  /// True when either duplicate flag is set.
  bool get isDuplicate => duplicateOfExisting || duplicateWithinFile;

  /// Copies with the given fields replaced.
  PreviewRow copyWith({bool? duplicateOfExisting, bool? duplicateWithinFile}) {
    return PreviewRow(
      row: row,
      accountId: accountId,
      contentHash: contentHash,
      categoryId: categoryId,
      duplicateOfExisting: duplicateOfExisting ?? this.duplicateOfExisting,
      duplicateWithinFile: duplicateWithinFile ?? this.duplicateWithinFile,
    );
  }
}

/// The full pre-import picture: mapped rows, resolutions, duplicates.
///
/// Produced by [ImportService.prepareImport]; no rows are written.
@immutable
class ImportPreview {
  /// Creates the preview.
  const new({
    required this.rows,
    required this.targetAccountId,
    required this.currencyCode,
    required this.config,
  });

  /// Every data row (valid, error, blank, duplicate-flagged).
  final List<PreviewRow> rows;

  /// The chosen target account id.
  final String targetAccountId;

  /// The target account's currency — every amount parsed into it.
  final String currencyCode;

  /// The config this preview was built with.
  final ImportConfig config;

  /// Rows with a valid draft and no errors.
  int get validCount =>
      rows.where((r) => r.row.draft != null && !r.row.hasErrors).length;

  /// Rows with errors (skipped automatically on import).
  int get errorCount => rows.where((r) => r.row.hasErrors).length;

  /// Valid rows flagged as duplicates.
  int get duplicateCount => rows
      .where((r) => r.row.draft != null && !r.row.hasErrors && r.isDuplicate)
      .length;

  /// Fully blank rows (skipped silently).
  int get blankCount => rows.where((r) => r.row.isBlank).length;

  /// Earliest valid draft date, null when no valid rows.
  DateTime? get minDate {
    DateTime? min;
    for (final r in rows) {
      final draft = r.row.draft;
      if (draft == null || r.row.hasErrors) continue;
      if (min == null || draft.date.isBefore(min)) min = draft.date;
    }
    return min;
  }

  /// Latest valid draft date, null when no valid rows.
  DateTime? get maxDate {
    DateTime? max;
    for (final r in rows) {
      final draft = r.row.draft;
      if (draft == null || r.row.hasErrors) continue;
      if (max == null || draft.date.isAfter(max)) max = draft.date;
    }
    return max;
  }

  /// Account ids any valid row resolves to.
  Set<String> get involvedAccountIds => {
    for (final r in rows)
      if (r.row.draft != null && !r.row.hasErrors) r.accountId,
  };
}

/// The outcome of [ImportService.commitImport].
@immutable
class ImportResult {
  /// Creates the result.
  const new({required this.insertedCount, required this.skippedCount});

  /// Rows written.
  final int insertedCount;

  /// Valid rows not written (duplicates the user excluded, re-detected
  /// duplicates) plus error/blank rows.
  final int skippedCount;
}

/// Validates, maps, resolves, and duplicate-checks CSV rows for import.
///
/// Follows the repo's service pattern: validated writes inside one
/// Drift transaction, dedicated exception types, Riverpod providers —
/// never direct SQL from the UI.
class ImportService {
  /// Creates the service on the given database.
  const new(this._db);

  final AppDatabase _db;

  /// Builds the full pre-import preview. Writes nothing.
  ///
  /// Throws [ImportValidationException] when the config or the target
  /// account is invalid.
  Future<ImportPreview> prepareImport({
    required List<List<String>> dataRows,
    required ImportConfig config,
    required String targetAccountId,
  }) async {
    final targetAccount = await _db.accountsDao.getAccount(targetAccountId);
    if (targetAccount == null) {
      throw const ImportValidationException([
        ImportConfigError.targetAccountRequired,
      ]);
    }
    var columnCount = 0;
    for (final row in dataRows) {
      if (row.length > columnCount) columnCount = row.length;
    }
    if (dataRows.isEmpty) {
      throw const ImportValidationException([ImportConfigError.noDataRows]);
    }
    final configErrors = config.validate(columnCount);
    if (configErrors.isNotEmpty) {
      throw ImportValidationException(configErrors);
    }
    final currencyCode = targetAccount.currencyCode;

    // 1. Pure row mapping.
    final mapped = <ImportedRow>[
      for (var i = 0; i < dataRows.length; i++)
        mapImportRow(
          cells: dataRows[i],
          config: config,
          currencyCode: currencyCode,
          sourceIndex: i,
        ),
    ];

    // 2. Resolve account/category names (case-insensitive, exact first).
    // Archived accounts/categories never match: importing into a hidden
    // account or a retired category would corrupt reports silently.
    final accounts = await _db.accountsDao.getAccounts();
    final categories = await _db.categoriesDao.getCategories();

    final previewRows = <PreviewRow>[];
    for (final row in mapped) {
      final draft = row.draft;
      if (draft == null) {
        previewRows.add(
          PreviewRow(row: row, accountId: targetAccountId, contentHash: ''),
        );
        continue;
      }
      final errors = row.errors.toList();
      var accountId = targetAccountId;
      if (draft.accountName != null) {
        final match = _matchByName(draft.accountName!, [
          for (final a in accounts) (a.name, a.id),
        ]);
        if (match == null) {
          errors.add(ImportRowError.unknownAccount);
        } else {
          accountId = match;
        }
      }
      String? categoryId;
      final warnings = row.warnings.toList();
      var unknownCategoryName = row.unknownCategoryName;
      if (draft.categoryName != null) {
        final match = _matchCategory(draft, categories);
        if (match == null) {
          warnings.add(ImportRowWarning.unknownCategory);
          unknownCategoryName = draft.categoryName;
        } else {
          categoryId = match;
        }
      }
      previewRows.add(
        PreviewRow(
          row: ImportedRow(
            sourceIndex: row.sourceIndex,
            draft: errors.isEmpty ? draft : null,
            errors: errors,
            warnings: warnings,
            unknownCategoryName: unknownCategoryName,
          ),
          accountId: accountId,
          categoryId: categoryId,
          contentHash: errors.isEmpty
              ? importContentHash(
                  date: draft.date,
                  amountMinor: draft.amountMinor,
                  accountId: accountId,
                  payee: draft.payee,
                  note: draft.note,
                )
              : '',
        ),
      );
    }

    final preview = ImportPreview(
      rows: previewRows,
      targetAccountId: targetAccountId,
      currencyCode: currencyCode,
      config: config,
    );
    return await _withDuplicates(preview);
  }

  /// Inserts every valid, non-excluded row in one DB transaction.
  ///
  /// [includedDuplicateIndexes] holds the `sourceIndex` values of
  /// duplicate rows the user chose to import anyway in the "review
  /// duplicates" step. Error and blank rows never import. Duplicate
  /// detection re-runs inside the transaction, so rows added between
  /// preview and commit are still caught.
  Future<ImportResult> commitImport({
    required ImportPreview preview,
    required Set<int> includedDuplicateIndexes,
  }) {
    return _db.transaction(() async {
      final existing = await _existingHashes(preview);
      var inserted = 0;
      var skipped = 0;
      for (final previewRow in preview.rows) {
        final row = previewRow.row;
        final draft = row.draft;
        if (row.isBlank || row.hasErrors || draft == null) {
          skipped++;
          continue;
        }
        final forced = includedDuplicateIndexes.contains(row.sourceIndex);
        if (!forced &&
            (previewRow.isDuplicate ||
                existing.contains(previewRow.contentHash))) {
          skipped++;
          continue;
        }
        await _db.transactionsDao.createTransaction(
          type: draft.type,
          amountMinor: draft.amountMinor,
          currencyCode: preview.currencyCode,
          accountId: previewRow.accountId,
          occurredAt: draft.date,
          categoryId: previewRow.categoryId,
          payee: draft.payee,
          note: draft.note,
        );
        inserted++;
      }
      return ImportResult(insertedCount: inserted, skippedCount: skipped);
    });
  }

  /// Flags duplicates against the database and within the file.
  Future<ImportPreview> _withDuplicates(ImportPreview preview) async {
    final existing = await _existingHashes(preview);
    final seen = <String>{};
    final rows = <PreviewRow>[];
    for (final previewRow in preview.rows) {
      final row = previewRow.row;
      if (row.draft == null || row.hasErrors) {
        rows.add(previewRow);
        continue;
      }
      final ofExisting = existing.contains(previewRow.contentHash);
      final withinFile = !seen.add(previewRow.contentHash);
      rows.add(
        previewRow.copyWith(
          duplicateOfExisting: ofExisting,
          duplicateWithinFile: withinFile,
        ),
      );
    }
    return ImportPreview(
      rows: rows,
      targetAccountId: preview.targetAccountId,
      currencyCode: preview.currencyCode,
      config: preview.config,
    );
  }

  /// Hashes of non-deleted transactions in the preview's date window
  /// and involved accounts.
  ///
  /// Soft-deleted rows are deliberately excluded: deleting a bad import
  /// and re-importing the fixed file must not flag every row.
  Future<Set<String>> _existingHashes(ImportPreview preview) async {
    final min = preview.minDate;
    final max = preview.maxDate;
    final accountIds = preview.involvedAccountIds;
    if (min == null || max == null || accountIds.isEmpty) {
      return const {};
    }
    final existing = await _db.transactionsDao.getTransactions(
      from: min,
      to: dayAfter(max),
    );
    return {
      for (final t in existing)
        if (accountIds.contains(t.accountId))
          importContentHash(
            date: dateOnly(t.occurredAt),
            amountMinor: t.amountMinor,
            accountId: t.accountId,
            payee: t.payee,
            note: t.note,
          ),
    };
  }

  /// Case-insensitive name match over `(name, id)` pairs; exact
  /// (case-sensitive) match wins over case-insensitive.
  String? _matchByName(String name, List<(String, String)> candidates) {
    for (final (candidateName, id) in candidates) {
      if (candidateName == name) return id;
    }
    final lower = name.toLowerCase();
    for (final (candidateName, id) in candidates) {
      if (candidateName.toLowerCase() == lower) return id;
    }
    return null;
  }

  /// Matches a draft's category name to a category id.
  ///
  /// Returns null (→ "unknown category" warning, row imports
  /// uncategorized) when the name matches nothing, or when the match's
  /// kind conflicts with the row type — an income category on an
  /// expense row would corrupt category reports.
  String? _matchCategory(ImportedDraft draft, List<Category> categories) {
    final name = draft.categoryName!;
    final expectedKind = draft.type == TransactionType.expense
        ? CategoryKind.expense
        : CategoryKind.income;
    String? caseInsensitive;
    for (final c in categories) {
      if (c.kind != expectedKind) continue;
      if (c.name == name) return c.id;
      caseInsensitive ??= c.name.toLowerCase() == name.toLowerCase()
          ? c.id
          : null;
    }
    return caseInsensitive;
  }
}
