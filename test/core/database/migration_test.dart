import 'dart:io';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/recurring_rules.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_database.dart';

/// Opens [AppDatabase] on a temp file, downgrades it to a genuine v1 shape
/// (app_meta + settings only, user_version 1, seeded data), closes it, and
/// reopens it — the reopen triggers the real v1 -> v2 migration.
Future<AppDatabase> openMigratedDatabase() async {
  final dir = await Directory.systemTemp.createTemp('budgetwise_migration');
  final file = File('${dir.path}/migration.db');

  final setup = AppDatabase(DatabaseConnection(NativeDatabase(file)));
  // Trigger onCreate (v5), then strip the v2+v3 tables to get a v1-shaped DB.
  await setup.select(setup.appMeta).get();
  await setup.customStatement('DROP TABLE recurring_rules');
  await setup.customStatement('DROP TABLE budget_categories');
  await setup.customStatement('DROP TABLE budgets');
  await setup.customStatement('DROP TABLE transactions');
  await setup.customStatement('DROP TABLE categories');
  await setup.customStatement('DROP TABLE accounts');
  await setup
      .into(setup.appMeta)
      .insert(
        const AppMetaCompanion(
          id: Value(1),
          schemaVersion: Value(1),
          installId: Value('install-1'),
        ),
      );
  await setup
      .into(setup.settings)
      .insert(
        const SettingsCompanion(
          key: Value('currency'),
          valueText: Value('"USD"'),
        ),
      );
  await setup.customStatement('PRAGMA user_version = 1');
  await setup.close();

  final db = AppDatabase(DatabaseConnection(NativeDatabase(file)));
  // First query triggers the v1 -> v2 migration.
  await db.select(db.accounts).get();
  return db;
}

/// Opens [AppDatabase] on a temp file, downgrades it to a genuine v2 shape
/// (everything except budgets + budget_categories, user_version 2, seeded
/// data), closes it, and reopens it — the reopen triggers the real
/// v2 -> v3 migration.
Future<AppDatabase> openV2Database() async {
  final dir = await Directory.systemTemp.createTemp('budgetwise_migration_v3');
  final file = File('${dir.path}/migration.db');

  final setup = AppDatabase(DatabaseConnection(NativeDatabase(file)));
  // Trigger onCreate (v5), then strip the v3+v4 additions to get a v2-shaped
  // DB. (Dropping the transactions table would take its indexes with it,
  // but the table itself is v2, so drop just the v4 indexes explicitly.)
  await setup.select(setup.appMeta).get();
  await setup.customStatement('DROP TABLE recurring_rules');
  await setup.customStatement('DROP TABLE budget_categories');
  await setup.customStatement('DROP TABLE budgets');
  for (final name in [
    'idx_transactions_occurred_at',
    'idx_transactions_account_id',
    'idx_transactions_category_id',
    'idx_transactions_type',
    'idx_transactions_payee',
  ]) {
    await setup.customStatement('DROP INDEX $name');
  }

  final accountId = await setup.accountsDao.createAccount(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'PHP',
  );
  final categoryId = await setup.categoriesDao.createCategory(
    name: 'Food',
    kind: CategoryKind.expense,
  );
  await setup.transactionsDao.createTransaction(
    type: TransactionType.expense,
    amountMinor: 1000,
    currencyCode: 'PHP',
    accountId: accountId,
    categoryId: categoryId,
    occurredAt: DateTime(2026, 9, 15),
  );
  await setup.customStatement('PRAGMA user_version = 2');
  await setup.close();

  final db = AppDatabase(DatabaseConnection(NativeDatabase(file)));
  // First query triggers the v2 -> v3 migration.
  await db.select(db.budgets).get();
  return db;
}

/// Opens [AppDatabase] on a temp file, downgrades it to a genuine v3 shape
/// (full v3 schema minus the v4 report indexes, user_version 3, seeded
/// data), closes it, and reopens it — the reopen triggers the real
/// v3 -> v4 migration.
Future<AppDatabase> openV3Database() async {
  final dir = await Directory.systemTemp.createTemp('budgetwise_migration_v4');
  final file = File('${dir.path}/migration.db');

  final setup = AppDatabase(DatabaseConnection(NativeDatabase(file)));
  // Trigger onCreate (v5), then strip the v4 indexes and the v5 table to
  // get a v3-shaped DB.
  await setup.select(setup.appMeta).get();
  await setup.customStatement('DROP TABLE recurring_rules');
  for (final name in [
    'idx_transactions_occurred_at',
    'idx_transactions_account_id',
    'idx_transactions_category_id',
    'idx_transactions_type',
    'idx_transactions_payee',
  ]) {
    await setup.customStatement('DROP INDEX $name');
  }

  final accountId = await setup.accountsDao.createAccount(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'PHP',
  );
  await setup.transactionsDao.createTransaction(
    type: TransactionType.expense,
    amountMinor: 4200,
    currencyCode: 'PHP',
    accountId: accountId,
    occurredAt: DateTime(2026, 9, 15),
    payee: 'Jollibee',
  );
  await setup.customStatement('PRAGMA user_version = 3');
  await setup.close();

  final db = AppDatabase(DatabaseConnection(NativeDatabase(file)));
  // First query triggers the v3 -> v4 migration.
  await db.select(db.transactions).get();
  return db;
}

/// Opens [AppDatabase] on a temp file, downgrades it to a genuine v4 shape
/// (full v4 schema minus the v5 recurring_rules table, user_version 4,
/// seeded data), closes it, and reopens it — the reopen triggers the real
/// v4 -> v5 migration.
Future<AppDatabase> openV4Database() async {
  final dir = await Directory.systemTemp.createTemp('budgetwise_migration_v5');
  final file = File('${dir.path}/migration.db');

  final setup = AppDatabase(DatabaseConnection(NativeDatabase(file)));
  // Trigger onCreate (v5), then strip the v5 table to get a v4-shaped DB.
  await setup.select(setup.appMeta).get();
  await setup.customStatement('DROP TABLE recurring_rules');

  final accountId = await setup.accountsDao.createAccount(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'PHP',
  );
  final categoryId = await setup.categoriesDao.createCategory(
    name: 'Housing',
    kind: CategoryKind.expense,
  );
  await setup.transactionsDao.createTransaction(
    type: TransactionType.expense,
    amountMinor: 50000,
    currencyCode: 'PHP',
    accountId: accountId,
    categoryId: categoryId,
    occurredAt: DateTime(2026, 9, 15),
    payee: 'Landlord',
  );
  await setup.customStatement('PRAGMA user_version = 4');
  await setup.close();

  final db = AppDatabase(DatabaseConnection(NativeDatabase(file)));
  // First query triggers the v4 -> v5 migration.
  await db.select(db.transactions).get();
  return db;
}

void main() {
  group('migration v1 -> v2', () {
    test('preserves v1 data and creates the new tables', () async {
      final db = await openMigratedDatabase();
      addTearDown(db.close);

      // v1 data survived the migration.
      final meta = await db.select(db.appMeta).getSingle();
      expect(meta.id, 1);
      expect(meta.schemaVersion, 1);
      expect(meta.seededDefaults, isFalse);
      expect(meta.installId, 'install-1');

      final setting = await (db.select(
        db.settings,
      )..where((s) => s.key.equals('currency'))).getSingle();
      expect(setting.valueText, '"USD"');

      // New v2 tables exist and start empty.
      expect(await db.select(db.categories).get(), isEmpty);
      expect(await db.select(db.transactions).get(), isEmpty);

      // Schema version is stamped at 5 (the migration runs every step
      // from the old version up to the current one).
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), 5);
    });

    test('fresh installs create the current schema directly', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      await db.select(db.transactions).get();

      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), 5);
    });
  });

  group('migration v2 -> v3', () {
    test('preserves v2 data and creates the budget tables', () async {
      final db = await openV2Database();
      addTearDown(db.close);

      // v2 data survived the migration.
      final account = await db.select(db.accounts).getSingle();
      expect(account.name, 'Cash');

      final category = await db.select(db.categories).getSingle();
      expect(category.name, 'Food');

      final transaction = await db.select(db.transactions).getSingle();
      expect(transaction.amountMinor, 1000);

      // New v3 tables exist and start empty.
      expect(await db.select(db.budgets).get(), isEmpty);
      expect(await db.select(db.budgetCategories).get(), isEmpty);

      // Schema version is stamped at 5.
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), 5);
    });

    test('fresh installs create the v5 schema directly', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      await db.select(db.budgetCategories).get();

      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), 5);
    });
  });

  group('migration v3 -> v4', () {
    test('preserves v3 data and creates the report indexes', () async {
      final db = await openV3Database();
      addTearDown(db.close);

      // v3 data survived the migration.
      final account = await db.select(db.accounts).getSingle();
      expect(account.name, 'Cash');

      final transaction = await db.select(db.transactions).getSingle();
      expect(transaction.amountMinor, 4200);
      expect(transaction.payee, 'Jollibee');

      // The five v4 report indexes exist now.
      final indexes = await db
          .customSelect('PRAGMA index_list(transactions)')
          .get();
      final names = {for (final row in indexes) row.read<String>('name')};
      expect(
        names,
        containsAll([
          'idx_transactions_occurred_at',
          'idx_transactions_account_id',
          'idx_transactions_category_id',
          'idx_transactions_type',
          'idx_transactions_payee',
        ]),
      );

      // Schema version is stamped at 5.
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), 5);
    });

    test('fresh installs create the v5 schema directly', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      await db.select(db.transactions).get();

      final indexes = await db
          .customSelect('PRAGMA index_list(transactions)')
          .get();
      final names = {for (final row in indexes) row.read<String>('name')};
      expect(
        names,
        containsAll([
          'idx_transactions_occurred_at',
          'idx_transactions_account_id',
          'idx_transactions_category_id',
          'idx_transactions_type',
          'idx_transactions_payee',
        ]),
      );

      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), 5);
    });
  });

  group('migration v4 -> v5', () {
    test(
      'preserves v4 data and creates the empty recurring_rules table',
      () async {
        final db = await openV4Database();
        addTearDown(db.close);

        // v4 data survived the migration.
        final account = await db.select(db.accounts).getSingle();
        expect(account.name, 'Cash');

        final category = await db.select(db.categories).getSingle();
        expect(category.name, 'Housing');

        final transaction = await db.select(db.transactions).getSingle();
        expect(transaction.amountMinor, 50000);
        expect(transaction.payee, 'Landlord');

        // The new v5 table exists and starts empty.
        expect(await db.select(db.recurringRules).get(), isEmpty);

        // The DAO works against the migrated table.
        final ruleId = await db.recurringRulesDao.createRule(
          name: 'Rent',
          type: TransactionType.expense,
          amountMinor: 50000,
          currencyCode: 'PHP',
          accountId: account.id,
          categoryId: category.id,
          frequency: RecurrenceFrequency.monthly,
          startDate: DateTime(2026, 10, 5),
          mode: RecurringMode.autoPost,
        );
        final rule = await db.recurringRulesDao.getRule(ruleId);
        expect(rule, isNotNull);
        expect(rule!.frequency, RecurrenceFrequency.monthly);

        // Schema version is stamped at 5.
        final version = await db
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(version.read<int>('user_version'), 5);
      },
    );

    test('fresh installs create the v5 schema directly', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      expect(await db.select(db.recurringRules).get(), isEmpty);

      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), 5);
    });
  });
}
