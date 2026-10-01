import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/features/import_export/data/import_service.dart';
import 'package:budgetwise/features/import_export/domain/import_config.dart';
import 'package:budgetwise/features/import_export/domain/import_row.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// Seeded ids for the service tests.
typedef _Seed = ({String accountId, String groceriesId, String salaryId});

Future<_Seed> _seed(AppDatabase db) async {
  final accountId = await db.accountsDao.createAccount(
    name: 'Checking',
    type: AccountType.cash,
    currencyCode: 'USD',
  );
  final groceriesId = await db.categoriesDao.createCategory(
    name: 'Groceries',
    kind: CategoryKind.expense,
  );
  final salaryId = await db.categoriesDao.createCategory(
    name: 'Salary',
    kind: CategoryKind.income,
  );
  return (accountId: accountId, groceriesId: groceriesId, salaryId: salaryId);
}

const _basicConfig = ImportConfig(
  hasHeader: false,
  dateColumn: 0,
  payeeColumn: 1,
  amountColumn: 2,
);

ImportService _service(AppDatabase db) => ImportService(db);

Future<List<Transaction>> _allTransactions(AppDatabase db) =>
    db.select(db.transactions).get();

void main() {
  group('ImportService.prepareImport', () {
    test('maps rows and resolves category names', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final seed = await _seed(db);

      final preview = await _service(db).prepareImport(
        dataRows: [
          ['2026-09-28', 'Whole Foods', '-84.32', 'Groceries'],
          ['2026-09-29', 'Acme Corp', '2500.00', 'Salary'],
          ['2026-09-30', 'Mystery Store', '-5.00', 'No Such Category'],
        ],
        config: _basicConfig.copyWith(categoryColumn: () => 3),
        targetAccountId: seed.accountId,
      );

      expect(preview.rows.length, 3);
      expect(preview.rows.every((r) => !r.row.hasErrors), isTrue);
      expect(preview.rows[0].accountId, seed.accountId);
      expect(preview.rows[0].categoryId, seed.groceriesId);
      expect(preview.rows[1].categoryId, seed.salaryId);

      // Unknown category: warning, left uncategorized.
      final unknown = preview.rows[2];
      expect(unknown.row.warnings, contains(ImportRowWarning.unknownCategory));
      expect(unknown.categoryId, isNull);

      expect(preview.currencyCode, 'USD');
      expect(preview.validCount, 3);
    });

    test('flags duplicates within the file', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final seed = await _seed(db);

      final preview = await _service(db).prepareImport(
        dataRows: [
          ['2026-09-28', 'Whole Foods', '-84.32'],
          ['2026-09-28', 'Whole Foods', '-84.32'],
          ['2026-09-29', 'Other Store', '-84.32'],
        ],
        config: _basicConfig,
        targetAccountId: seed.accountId,
      );

      expect(preview.rows[0].duplicateWithinFile, isFalse);
      expect(preview.rows[1].duplicateWithinFile, isTrue);
      expect(preview.rows[2].duplicateWithinFile, isFalse);
      expect(preview.duplicateCount, 1);
    });

    test('flags duplicates of existing database rows', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final seed = await _seed(db);
      await db.transactionsDao.createTransaction(
        type: TransactionType.expense,
        amountMinor: 8432,
        currencyCode: 'USD',
        accountId: seed.accountId,
        occurredAt: DateTime(2026, 9, 28),
        categoryId: seed.groceriesId,
        payee: 'Whole Foods',
      );

      final preview = await _service(db).prepareImport(
        dataRows: [
          ['2026-09-28', 'Whole Foods', '-84.32'],
        ],
        config: _basicConfig,
        targetAccountId: seed.accountId,
      );

      expect(preview.rows[0].duplicateOfExisting, isTrue);
      expect(preview.duplicateCount, 1);
    });

    test('soft-deleted rows are not duplicates', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final seed = await _seed(db);
      final id = await db.transactionsDao.createTransaction(
        type: TransactionType.expense,
        amountMinor: 8432,
        currencyCode: 'USD',
        accountId: seed.accountId,
        occurredAt: DateTime(2026, 9, 28),
        payee: 'Whole Foods',
      );
      await db.transactionsDao.softDeleteTransaction(id);

      final preview = await _service(db).prepareImport(
        dataRows: [
          ['2026-09-28', 'Whole Foods', '-84.32'],
        ],
        config: _basicConfig,
        targetAccountId: seed.accountId,
      );

      expect(preview.rows[0].duplicateOfExisting, isFalse);
      expect(preview.duplicateCount, 0);
    });

    test('unknown account name is a row error', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final seed = await _seed(db);

      final preview = await _service(db).prepareImport(
        dataRows: [
          ['2026-09-28', 'Store', '-5.00', 'No Such Account'],
        ],
        config: _basicConfig.copyWith(accountColumn: () => 3),
        targetAccountId: seed.accountId,
      );

      expect(
        preview.rows[0].row.errors,
        contains(ImportRowError.unknownAccount),
      );
      expect(preview.errorCount, 1);
    });

    test('a kind-mismatched category resolves to uncategorized', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final seed = await _seed(db);

      // 'Groceries' is an expense category; the row is income.
      final preview = await _service(db).prepareImport(
        dataRows: [
          ['2026-09-29', 'Acme Corp', '2500.00', 'Groceries'],
        ],
        config: _basicConfig.copyWith(categoryColumn: () => 3),
        targetAccountId: seed.accountId,
      );

      expect(
        preview.rows[0].row.warnings,
        contains(ImportRowWarning.unknownCategory),
      );
      expect(preview.rows[0].categoryId, isNull);
    });

    test('throws ImportValidationException for a bad target account', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      await _seed(db);

      expect(
        () => _service(db).prepareImport(
          dataRows: [
            ['2026-09-28', 'Store', '-5.00'],
          ],
          config: _basicConfig,
          targetAccountId: 'does-not-exist',
        ),
        throwsA(
          isA<ImportValidationException>().having(
            (e) => e.errors,
            'errors',
            contains(ImportConfigError.targetAccountRequired),
          ),
        ),
      );
    });

    test('throws ImportValidationException for an invalid config', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final seed = await _seed(db);

      expect(
        () => _service(db).prepareImport(
          dataRows: [
            ['2026-09-28', 'Store', '-5.00'],
          ],
          config: const ImportConfig(),
          targetAccountId: seed.accountId,
        ),
        throwsA(isA<ImportValidationException>()),
      );
    });

    test(
      'throws ImportValidationException when there are no data rows',
      () async {
        final db = openTestDatabase();
        addTearDown(db.close);
        final seed = await _seed(db);

        expect(
          () => _service(db).prepareImport(
            dataRows: [],
            config: _basicConfig,
            targetAccountId: seed.accountId,
          ),
          throwsA(
            isA<ImportValidationException>().having(
              (e) => e.errors,
              'errors',
              contains(ImportConfigError.noDataRows),
            ),
          ),
        );
      },
    );
  });

  group('ImportService.commitImport', () {
    test('inserts valid rows, skips errors and excluded duplicates', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final seed = await _seed(db);

      final preview = await _service(db).prepareImport(
        dataRows: [
          ['2026-09-28', 'Whole Foods', '-84.32'],
          ['2026-09-28', 'Whole Foods', '-84.32'], // within-file duplicate
          ['bad-date', 'Store', 'not-a-number'], // error row
          ['2026-09-29', 'Acme Corp', '2500.00'],
        ],
        config: _basicConfig,
        targetAccountId: seed.accountId,
      );

      final result = await _service(db)
          .commitImport(preview: preview, includedDuplicateIndexes: {});

      expect(result.insertedCount, 2);
      expect(result.skippedCount, 2);
      final transactions = await _allTransactions(db);
      expect(transactions.length, 2);
      expect(
        transactions.map((t) => t.amountMinor),
        containsAll([8432, 250000]),
      );
      final expense = transactions.firstWhere(
        (t) => t.type == TransactionType.expense,
      );
      expect(expense.payee, 'Whole Foods');
      expect(expense.accountId, seed.accountId);
      expect(expense.currencyCode, 'USD');
      expect(expense.occurredAt, DateTime(2026, 9, 28));
    });

    test('user-selected duplicates are included', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final seed = await _seed(db);

      final preview = await _service(db).prepareImport(
        dataRows: [
          ['2026-09-28', 'Whole Foods', '-84.32'],
          ['2026-09-28', 'Whole Foods', '-84.32'],
        ],
        config: _basicConfig,
        targetAccountId: seed.accountId,
      );
      expect(preview.rows[1].duplicateWithinFile, isTrue);

      final result = await _service(db).commitImport(
        preview: preview,
        includedDuplicateIndexes: {preview.rows[1].row.sourceIndex},
      );

      expect(result.insertedCount, 2);
      expect((await _allTransactions(db)).length, 2);
    });

    test(
      'a second commit inserts nothing new (duplicates re-detected)',
      () async {
        final db = openTestDatabase();
        addTearDown(db.close);
        final seed = await _seed(db);

        final first = await _service(db).prepareImport(
          dataRows: [
            ['2026-09-28', 'Whole Foods', '-84.32'],
          ],
          config: _basicConfig,
          targetAccountId: seed.accountId,
        );
        final firstResult = await _service(db)
            .commitImport(preview: first, includedDuplicateIndexes: {});
        expect(firstResult.insertedCount, 1);

        // A fresh prepare of the same file now flags the row as a duplicate
        // of the row the first commit wrote.
        final second = await _service(db).prepareImport(
          dataRows: [
            ['2026-09-28', 'Whole Foods', '-84.32'],
          ],
          config: _basicConfig,
          targetAccountId: seed.accountId,
        );
        expect(second.rows[0].duplicateOfExisting, isTrue);
        final secondResult = await _service(db)
            .commitImport(preview: second, includedDuplicateIndexes: {});
        expect(secondResult.insertedCount, 0);
        expect((await _allTransactions(db)).length, 1);
      },
    );

    test('blank rows are skipped silently', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final seed = await _seed(db);

      final preview = await _service(db).prepareImport(
        dataRows: [
          ['', '', ''],
          ['2026-09-28', 'Whole Foods', '-84.32'],
        ],
        config: _basicConfig,
        targetAccountId: seed.accountId,
      );
      final result = await _service(db)
          .commitImport(preview: preview, includedDuplicateIndexes: {});
      expect(result.insertedCount, 1);
      expect(result.skippedCount, 1);
    });
  });
}
