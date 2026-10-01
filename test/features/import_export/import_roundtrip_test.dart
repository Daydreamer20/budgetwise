import 'dart:convert';
import 'dart:io';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/features/import_export/data/import_service.dart';
import 'package:budgetwise/features/import_export/domain/csv_decode.dart';
import 'package:budgetwise/features/import_export/domain/csv_detect.dart';
import 'package:budgetwise/features/import_export/domain/csv_parse.dart';
import 'package:budgetwise/features/import_export/domain/import_config.dart';
import 'package:budgetwise/features/reports/data/transaction_csv.dart';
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

/// Reads `test/fixtures/import/roundtrip_dataset.json`.
Map<String, dynamic> _dataset() => jsonDecode(
  File('test/fixtures/import/roundtrip_dataset.json').readAsStringSync(),
) as Map<String, dynamic>;

/// Seeds a database from the dataset and returns the account/category name
/// maps plus the inserted transactions.
Future<({Map<String, String> accountNames, Map<String, String> categoryNames})>
_seedDataset(AppDatabase db, Map<String, dynamic> dataset) async {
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
  final categoryNames = <String, String>{};
  final categoryKinds = <String, CategoryKind>{};
  for (final c in dataset['categories'] as List) {
    final category = c as Map<String, dynamic>;
    final kind = (category['kind'] as String) == 'income'
        ? CategoryKind.income
        : CategoryKind.expense;
    final id = await db.categoriesDao.createCategory(
      name: category['name'] as String,
      kind: kind,
    );
    categoryNames[id] = category['name'] as String;
    categoryKinds[category['name'] as String] = kind;
  }
  final accountIds = {for (final e in accountNames.entries) e.value: e.key};
  final categoryIds = {for (final e in categoryNames.entries) e.value: e.key};
  for (final t in dataset['transactions'] as List) {
    final entry = t as Map<String, dynamic>;
    final date = entry['date'] as String;
    final category = entry['category'] as String;
    await db.transactionsDao.createTransaction(
      type: (entry['type'] as String) == 'income'
          ? TransactionType.income
          : TransactionType.expense,
      amountMinor: entry['amountMinor'] as int,
      currencyCode: entry['currency'] as String,
      accountId: accountIds[entry['account'] as String]!,
      occurredAt: DateTime.parse(date),
      categoryId: category.isEmpty ? null : categoryIds[category],
      payee: entry['payee'] as String,
      note: (entry['note'] as String).isEmpty ? null : entry['note'] as String,
    );
  }
  return (accountNames: accountNames, categoryNames: categoryNames);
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

/// The config that reads the Phase 3 export format back in.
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
  test('export -> import round-trips all dataset fields', () async {
    final dataset = _dataset();

    // Source database, seeded from the dataset.
    final sourceDb = openTestDatabase();
    addTearDown(sourceDb.close);
    final names = await _seedDataset(sourceDb, dataset);
    final sourceTransactions = await sourceDb
        .select(sourceDb.transactions)
        .get();

    // Export with the Phase 3 CSV builder.
    final csv = buildTransactionCsv(
      rows: sourceTransactions,
      accountNames: names.accountNames,
      categoryNames: names.categoryNames,
    );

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
    expect(result.insertedCount, sourceTransactions.length);

    // Field-multiset equality (ids regenerate, so they are excluded).
    final sourceFields = await _fields(sourceDb);
    final targetFields = await _fields(targetDb);
    String key(_Fields f) => [
      f.date.toIso8601String(),
      f.type.name,
      f.amountMinor.toString(),
      f.account,
      f.category ?? '',
      f.payee ?? '',
      f.note ?? '',
    ].join('|');
    final sourceKeys = sourceFields.map(key).toList()..sort();
    final targetKeys = targetFields.map(key).toList()..sort();
    expect(targetKeys, sourceKeys);
  });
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
