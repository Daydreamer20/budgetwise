import 'dart:convert';
import 'dart:io';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/import_export/data/export_providers.dart';
import 'package:budgetwise/features/import_export/data/exporter.dart';
import 'package:budgetwise/features/import_export/data/import_service.dart';
import 'package:budgetwise/features/import_export/domain/csv_decode.dart';
import 'package:budgetwise/features/import_export/domain/csv_detect.dart';
import 'package:budgetwise/features/import_export/domain/csv_parse.dart';
import 'package:budgetwise/features/import_export/domain/import_config.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// A transaction's comparable fields: everything the export writes and the
/// import must restore (ids are regenerated, so they are excluded).
typedef _Fields = ({
  DateTime date,
  TransactionType type,
  int amountMinor,
  String account,
  String? category,
  String? payee,
  String? note,
});

/// The export filter window used by this test: September 2026.
final _filterPeriod = DatePeriod(
  start: DateTime(2026, 9),
  end: DateTime(2026, 9, 30),
);

/// Reads `test/fixtures/import/export_roundtrip_dataset.json`.
Map<String, dynamic> _dataset() => jsonDecode(
  File('test/fixtures/import/export_roundtrip_dataset.json').readAsStringSync(),
) as Map<String, dynamic>;

/// Seeds a database from the dataset: accounts, categories, transactions
/// (honoring `deleted: true`) and transfers.
Future<void> _seedDataset(AppDatabase db, Map<String, dynamic> dataset) async {
  final accountIds = <String, String>{};
  for (final a in dataset['accounts'] as List) {
    final account = a as Map<String, dynamic>;
    final id = await db.accountsDao.createAccount(
      name: account['name'] as String,
      type: AccountType.cash,
      currencyCode: account['currency'] as String,
    );
    accountIds[account['name'] as String] = id;
  }
  final categoryIds = <String, String>{};
  for (final c in dataset['categories'] as List) {
    final category = c as Map<String, dynamic>;
    final id = await db.categoriesDao.createCategory(
      name: category['name'] as String,
      kind: (category['kind'] as String) == 'income'
          ? CategoryKind.income
          : CategoryKind.expense,
    );
    categoryIds[category['name'] as String] = id;
  }
  for (final t in dataset['transactions'] as List) {
    final entry = t as Map<String, dynamic>;
    final category = entry['category'] as String;
    final id = await db.transactionsDao.createTransaction(
      type: (entry['type'] as String) == 'income'
          ? TransactionType.income
          : TransactionType.expense,
      amountMinor: entry['amountMinor'] as int,
      currencyCode: entry['currency'] as String,
      accountId: accountIds[entry['account'] as String]!,
      occurredAt: DateTime.parse(entry['date'] as String),
      categoryId: category.isEmpty ? null : categoryIds[category],
      payee: entry['payee'] as String?,
      note: (entry['note'] as String?)?.isEmpty ?? true
          ? null
          : entry['note'] as String?,
    );
    if (entry['deleted'] == true) {
      await db.transactionsDao.softDeleteTransaction(id);
    }
  }
  for (final t in dataset['transfers'] as List) {
    final entry = t as Map<String, dynamic>;
    await db.transactionsDao.createTransaction(
      type: TransactionType.transfer,
      amountMinor: entry['amountMinor'] as int,
      currencyCode: entry['currency'] as String,
      accountId: accountIds[entry['from'] as String]!,
      toAccountId: accountIds[entry['to'] as String],
      transferFeeMinor: entry['feeMinor'] as int,
      occurredAt: DateTime.parse(entry['date'] as String),
      note: entry['note'] as String?,
    );
  }
}

/// Seeds only accounts and categories (no transactions); returns the
/// account id → name map.
Future<Map<String, String>> _seedDatasetNamesOnly(
  AppDatabase db,
  Map<String, dynamic> dataset,
) async {
  final accountNames = <String, String>{};
  for (final a in dataset['accounts'] as List) {
    final account = a as Map<String, dynamic>;
    final id = await db.accountsDao.createAccount(
      name: account['name'] as String,
      type: AccountType.cash,
      currencyCode: account['currency'] as String,
    );
    accountNames[id] = account['name'] as String;
  }
  for (final c in dataset['categories'] as List) {
    final category = c as Map<String, dynamic>;
    await db.categoriesDao.createCategory(
      name: category['name'] as String,
      kind: (category['kind'] as String) == 'income'
          ? CategoryKind.income
          : CategoryKind.expense,
    );
  }
  return accountNames;
}

/// The fixture rows the export filter is expected to emit: in-window,
/// not deleted, income/expense only.
List<_Fields> _expectedFields(Map<String, dynamic> dataset) {
  bool excluded(Map<String, dynamic> entry) {
    if (entry['deleted'] == true) return true;
    final date = DateTime.parse(entry['date'] as String);
    return !_filterPeriod.contains(date);
  }

  return [
    for (final t in dataset['transactions'] as List)
      if (!excluded(t as Map<String, dynamic>))
        (
          date: DateTime.parse(t['date'] as String),
          type: (t['type'] as String) == 'income'
              ? TransactionType.income
              : TransactionType.expense,
          amountMinor: t['amountMinor'] as int,
          account: t['account'] as String,
          category: (t['category'] as String).isEmpty
              ? null
              : t['category'] as String,
          payee: t['payee'] as String?,
          note: (t['note'] as String?)?.isEmpty ?? true
              ? null
              : t['note'] as String?,
        ),
  ];
}

Future<List<_Fields>> _fields(AppDatabase db) async {
  final accounts = {
    for (final a in await db.select(db.accounts).get()) a.id: a.name,
  };
  final categories = {
    for (final c in await db.select(db.categories).get()) c.id: c.name,
  };
  final rows = await db.select(db.transactions).get();
  return [
    for (final t in rows)
      (
        date: DateTime(t.occurredAt.year, t.occurredAt.month, t.occurredAt.day),
        type: t.type,
        amountMinor: t.amountMinor,
        account: accounts[t.accountId]!,
        category: t.categoryId == null ? null : categories[t.categoryId],
        payee: t.payee,
        note: t.note,
      ),
  ];
}

/// The config that reads the export format back in.
ImportConfig _exportConfig() => const ImportConfig(
  dateColumn: 1,
  amountColumn: 3,
  amountMode: AmountColumnMode.minorUnits,
  signConvention: SignConvention.positive,
  typeSource: ImportTypeSource.column,
  typeColumn: 2,
  typeValueMap: {
    'expense': TransactionType.expense,
    'income': TransactionType.income,
  },
  accountColumn: 5,
  categoryColumn: 6,
  payeeColumn: 7,
  noteColumn: 8,
);

void main() {
  test(
    'filter export -> import round-trips the filtered rows losslessly',
    () async {
      final dataset = _dataset();

      // Source database, seeded from the dataset.
      final sourceDb = openTestDatabase();
      addTearDown(sourceDb.close);
      await _seedDataset(sourceDb, dataset);

      // Export through the real provider path: the current transaction
      // filter (fixed to the fixture window) feeds the CSV builder.
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(sourceDb),
          currentTransactionFilterProvider.overrideWithValue(
            ReportFilter(period: _filterPeriod),
          ),
        ],
      );
      addTearDown(container.dispose);
      final exportData = await container.read(
        transactionCsvExportDataProvider.future,
      );
      final csv = const TransactionExporter().buildCsv(exportData);

      // The excluded rows never reach the file.
      expect(csv, contains('id,date,type,'));
      expect(csv, isNot(contains('outside the filter window')));
      expect(csv, isNot(contains('deleted row')));
      expect(csv, isNot(contains('ATM withdrawal')));
      // Four in-window income/expense rows are exported.
      expect(exportData.rows, hasLength(4));

      // Fresh target database, seeded with the same accounts/categories
      // (names must resolve).
      final targetDb = openTestDatabase();
      addTearDown(targetDb.close);
      final targetSeed = await _seedDatasetNamesOnly(targetDb, dataset);
      final targetAccountId = targetSeed.entries
          .firstWhere((e) => e.value == 'Checking')
          .key;

      // Import.
      final text = decodeImportBytes(csv.codeUnits);
      final delimiter = delimiterChar(detectDelimiter(text));
      final rows = parseCsvRows(text, fieldDelimiter: delimiter);
      final config = _exportConfig();
      expect(config.validate(rows.first.length), isEmpty);
      final preview = await ImportService(targetDb).prepareImport(
        dataRows: rows.sublist(1),
        config: config,
        targetAccountId: targetAccountId,
      );
      expect(preview.errorCount, 0);
      final result = await ImportService(targetDb)
          .commitImport(preview: preview, includedDuplicateIndexes: {});
      expect(result.insertedCount, 4);

      // Field-multiset equality (ids regenerate, so they are excluded).
      final expected = _expectedFields(dataset);
      final actual = await _fields(targetDb);
      String key(_Fields f) => [
        f.date.toIso8601String(),
        f.type.name,
        f.amountMinor.toString(),
        f.account,
        f.category ?? '',
        f.payee ?? '',
        f.note ?? '',
      ].join('|');
      final expectedKeys = expected.map(key).toList()..sort();
      final actualKeys = actual.map(key).toList()..sort();
      expect(actualKeys, expectedKeys);
    },
  );
}
