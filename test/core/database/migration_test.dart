import 'dart:io';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/debts.dart';
import 'package:budgetwise/core/database/tables/recurring_rules.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';

import 'test_database.dart';

/// Strips the v6 additions — the due_date column, the unique
/// (recurringRuleId, dueDate) index, and the recurring_skipped_occurrences
/// table — from a freshly created database, turning it into a genuine
/// pre-v6 shape. Called after seeding (the DAOs need the current schema)
/// and before stamping user_version.
Future<void> stripV6Additions(AppDatabase setup) async {
  await setup.customStatement('DROP TABLE recurring_skipped_occurrences');
  await setup.customStatement('DROP INDEX idx_transactions_recurring_rule_due');
  // The unique index must go before its column can be dropped.
  await setup.customStatement('ALTER TABLE transactions DROP COLUMN due_date');
}

/// Strips the v7 addition — the is_subscription column — from the
/// recurring_rules table, turning a freshly created database into a
/// genuine pre-v7 (v6) shape.
Future<void> stripV7Additions(AppDatabase setup) async {
  await setup.customStatement(
    'ALTER TABLE recurring_rules DROP COLUMN is_subscription',
  );
}

/// Strips the v8 additions — the goals, goal_contributions, debts, and
/// debt_payments tables (their indexes drop with the tables) — from a
/// freshly created database, turning it into a genuine pre-v8 (v7) shape.
Future<void> stripV8Additions(AppDatabase setup) async {
  await setup.customStatement('DROP TABLE goal_contributions');
  await setup.customStatement('DROP TABLE goals');
  await setup.customStatement('DROP TABLE debt_payments');
  await setup.customStatement('DROP TABLE debts');
}

/// Strips the v9 addition — the category_learning table — from a freshly
/// created database, turning it into a genuine pre-v9 (v8) shape.
Future<void> stripV9Additions(AppDatabase setup) async {
  await setup.customStatement('DROP TABLE category_learning');
}

/// Opens [AppDatabase] on a temp file, downgrades it to a genuine v1 shape
/// (app_meta + settings only, user_version 1, seeded data), closes it, and
/// reopens it — the reopen triggers the real v1 -> v2 migration.
Future<AppDatabase> openMigratedDatabase() async {
  final dir = await Directory.systemTemp.createTemp('budgetwise_migration');
  final file = File('${dir.path}/migration.db');

  final setup = AppDatabase(DatabaseConnection(NativeDatabase(file)));
  // Trigger onCreate (v7), then strip the v2+v3 tables to get a v1-shaped DB.
  await setup.select(setup.appMeta).get();
  await setup.customStatement('DROP TABLE recurring_rules');
  await setup.customStatement('DROP TABLE budget_categories');
  await setup.customStatement('DROP TABLE budgets');
  await setup.customStatement('DROP TABLE transactions');
  await setup.customStatement('DROP TABLE categories');
  await setup.customStatement('DROP TABLE accounts');
  await setup.customStatement('DROP TABLE goal_contributions');
  await setup.customStatement('DROP TABLE goals');
  await setup.customStatement('DROP TABLE debt_payments');
  await setup.customStatement('DROP TABLE debts');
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
  // Trigger onCreate (v7), then strip the v3+v4+v6 additions to get a
  // v2-shaped DB. (Dropping the transactions table would take its indexes
  // with it, but the table itself is v2, so drop just the v4 indexes
  // explicitly.)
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
  await stripV6Additions(setup);
  await stripV8Additions(setup);
  await setup.customStatement('PRAGMA user_version = 2');
  await setup.close();

  final db = AppDatabase(DatabaseConnection(NativeDatabase(file)));
  // First query triggers the v2 -> v3 migration.
  await db.select(db.budgets).get();
  return db;
}

/// Opens [AppDatabase] on a temp file, downgrades it to a genuine v3 shape
/// (full v3 schema minus the v4 report indexes and the v6 additions,
/// user_version 3, seeded data), closes it, and reopens it — the reopen
/// triggers the real v3 -> v4 migration.
Future<AppDatabase> openV3Database() async {
  final dir = await Directory.systemTemp.createTemp('budgetwise_migration_v4');
  final file = File('${dir.path}/migration.db');

  final setup = AppDatabase(DatabaseConnection(NativeDatabase(file)));
  // Trigger onCreate (v7), then strip the v4 indexes and the v5 table to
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
  await stripV6Additions(setup);
  await stripV8Additions(setup);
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
  // Trigger onCreate (v7), then strip the v5 table and the v6 additions to
  // get a v4-shaped DB.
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
  await stripV6Additions(setup);
  await stripV8Additions(setup);
  await setup.customStatement('PRAGMA user_version = 4');
  await setup.close();

  final db = AppDatabase(DatabaseConnection(NativeDatabase(file)));
  // First query triggers the v4 -> v5 migration.
  await db.select(db.transactions).get();
  return db;
}

/// Opens [AppDatabase] on a temp file, downgrades it to a genuine v5 shape
/// (full v5 schema minus the v6 additions: no `due_date` column, no unique
/// (recurringRuleId, dueDate) index, no recurring_skipped_occurrences
/// table; user_version 5, seeded data), closes it, and reopens it — the
/// reopen triggers the real v5 -> v6 migration.
///
/// The seed rows are written through the DAOs *before* the downgrade (while
/// `due_date` still exists); the downgrade then strips the column, so the
/// rows on disk are genuine v5 rows.
Future<AppDatabase> openV5Database() async {
  final dir = await Directory.systemTemp.createTemp('budgetwise_migration_v6');
  final file = File('${dir.path}/migration.db');

  final setup = AppDatabase(DatabaseConnection(NativeDatabase(file)));
  // Trigger onCreate (v7), then seed, then strip the v6 additions to get a
  // v5-shaped DB.
  await setup.select(setup.appMeta).get();
  final accountId = await setup.accountsDao.createAccount(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'PHP',
  );
  await setup.transactionsDao.createTransaction(
    type: TransactionType.expense,
    amountMinor: 7500,
    currencyCode: 'PHP',
    accountId: accountId,
    occurredAt: DateTime(2026, 9, 15),
    payee: 'Bookstore',
  );

  await stripV6Additions(setup);
  await stripV7Additions(setup);
  await stripV8Additions(setup);

  await setup.customStatement('PRAGMA user_version = 5');
  await setup.close();

  final db = AppDatabase(DatabaseConnection(NativeDatabase(file)));
  // First query triggers the v5 -> v6 migration.
  await db.select(db.transactions).get();
  return db;
}

/// Opens [AppDatabase] on a temp file, downgrades it to a genuine v6 shape
/// (full v6 schema minus the v7 is_subscription column on recurring_rules;
/// user_version 6, seeded data), closes it, and reopens it — the reopen
/// triggers the real v6 -> v7 migration.
///
/// The seed rows are written through the DAOs *before* the downgrade
/// (while `is_subscription` still exists); the downgrade then strips the
/// column, so the rows on disk are genuine v6 rows.
Future<AppDatabase> openV6Database() async {
  final dir = await Directory.systemTemp.createTemp('budgetwise_migration_v7');
  final file = File('${dir.path}/migration.db');

  final setup = AppDatabase(DatabaseConnection(NativeDatabase(file)));
  // Trigger onCreate (v7), then seed, then strip the v7 addition to get a
  // v6-shaped DB.
  await setup.select(setup.appMeta).get();
  final accountId = await setup.accountsDao.createAccount(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'PHP',
  );
  await setup.recurringRulesDao.createRule(
    name: 'Netflix',
    type: TransactionType.expense,
    amountMinor: 14900,
    currencyCode: 'PHP',
    accountId: accountId,
    frequency: RecurrenceFrequency.monthly,
    startDate: DateTime(2026, 10, 5),
    mode: RecurringMode.autoPost,
  );

  await stripV7Additions(setup);
  await stripV8Additions(setup);

  await setup.customStatement('PRAGMA user_version = 6');
  await setup.close();

  final db = AppDatabase(DatabaseConnection(NativeDatabase(file)));
  // First query triggers the v6 -> v7 migration.
  await db.select(db.recurringRules).get();
  return db;
}

/// Opens [AppDatabase] on a temp file, downgrades it to a genuine v7 shape
/// (full v7 schema minus the v8 goals/debts tables; user_version 7, seeded
/// data), closes it, and reopens it — the reopen triggers the real
/// v7 -> v8 migration.
///
/// The seed rows are written through the DAOs *before* the downgrade; the
/// downgrade then drops the four v8 tables, so the rows on disk are
/// genuine v7 rows.
Future<AppDatabase> openV7Database() async {
  final dir = await Directory.systemTemp.createTemp('budgetwise_migration_v8');
  final file = File('${dir.path}/migration.db');

  final setup = AppDatabase(DatabaseConnection(NativeDatabase(file)));
  // Trigger onCreate (v8), then seed, then strip the v8 additions to get a
  // v7-shaped DB.
  await setup.select(setup.appMeta).get();
  final accountId = await setup.accountsDao.createAccount(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'PHP',
  );
  await setup.transactionsDao.createTransaction(
    type: TransactionType.expense,
    amountMinor: 11000,
    currencyCode: 'PHP',
    accountId: accountId,
    occurredAt: DateTime(2026, 9, 15),
    payee: 'Bookstore',
  );

  await stripV8Additions(setup);

  await setup.customStatement('PRAGMA user_version = 7');
  await setup.close();

  final db = AppDatabase(DatabaseConnection(NativeDatabase(file)));
  // First query triggers the v7 -> v8 migration.
  await db.select(db.goals).get();
  return db;
}

/// Opens [AppDatabase] on a temp file, downgrades it to a genuine v8 shape
/// (full v8 schema minus the category_learning table; user_version 8,
/// seeded data), closes it, and reopens it — the reopen triggers the real
/// v8 -> v9 migration.
///
/// The seed rows are written through the DAOs *before* the downgrade; the
/// downgrade then drops the v9 table, so the rows on disk are genuine v8
/// rows.
Future<AppDatabase> openV8Database() async {
  final dir = await Directory.systemTemp.createTemp('budgetwise_migration_v9');
  final file = File('${dir.path}/migration.db');

  final setup = AppDatabase(DatabaseConnection(NativeDatabase(file)));
  // Trigger onCreate (v9), then seed, then strip the v9 addition to get a
  // v8-shaped DB.
  await setup.select(setup.appMeta).get();
  final accountId = await setup.accountsDao.createAccount(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'PHP',
  );
  final categoryId = await setup.categoriesDao.createCategory(
    name: 'Coffee',
    kind: CategoryKind.expense,
  );
  await setup.transactionsDao.createTransaction(
    type: TransactionType.expense,
    amountMinor: 15000,
    currencyCode: 'PHP',
    accountId: accountId,
    categoryId: categoryId,
    occurredAt: DateTime(2026, 9, 15),
    payee: 'Starbucks',
  );

  await stripV9Additions(setup);

  await setup.customStatement('PRAGMA user_version = 8');
  await setup.close();

  final db = AppDatabase(DatabaseConnection(NativeDatabase(file)));
  // First query triggers the v8 -> v9 migration.
  await db.select(db.categoryLearning).get();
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

      // Schema version is stamped at 8 (the migration runs every step
      // from the old version up to the current one).
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), 9);
    });

    test('fresh installs create the current schema directly', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      await db.select(db.transactions).get();

      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), 9);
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

      // Schema version is stamped at 9.
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), 9);
    });

    test('fresh installs create the v9 schema directly', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      await db.select(db.budgetCategories).get();

      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), 9);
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

      // Schema version is stamped at 9.
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), 9);
    });

    test('fresh installs create the v9 schema directly', () async {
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
      expect(version.read<int>('user_version'), 9);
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

        // Schema version is stamped at 9.
        final version = await db
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(version.read<int>('user_version'), 9);
      },
    );

    test('fresh installs create the v9 schema directly', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      expect(await db.select(db.recurringRules).get(), isEmpty);

      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), 9);
    });
  });

  group('migration v5 -> v6', () {
    test('preserves v5 data and adds dueDate, the unique index, and the '
        'skipped table', () async {
      final db = await openV5Database();
      addTearDown(db.close);

      // v5 data survived the migration; the new column reads as null.
      final transaction = await db.select(db.transactions).getSingle();
      expect(transaction.amountMinor, 7500);
      expect(transaction.payee, 'Bookstore');
      expect(transaction.dueDate, isNull);
      expect(transaction.recurringRuleId, isNull);

      // The unique (recurringRuleId, dueDate) index exists now.
      final indexes = await db
          .customSelect('PRAGMA index_list(transactions)')
          .get();
      final names = {for (final row in indexes) row.read<String>('name')};
      expect(names, contains('idx_transactions_recurring_rule_due'));

      // The skipped-occurrences table exists and starts empty.
      expect(await db.select(db.recurringSkippedOccurrences).get(), isEmpty);

      // Schema version is stamped at 9.
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), 9);
    });

    test('the unique index rejects a duplicate (rule, due date) row', () async {
      final db = await openV5Database();
      addTearDown(db.close);

      final account = await db.select(db.accounts).getSingle();
      final ruleId = await db.recurringRulesDao.createRule(
        name: 'Rent',
        type: TransactionType.expense,
        amountMinor: 50000,
        currencyCode: 'PHP',
        accountId: account.id,
        frequency: RecurrenceFrequency.monthly,
        startDate: DateTime(2026, 10, 5),
        mode: RecurringMode.autoPost,
      );
      final day = DateTime(2026, 10, 5);
      expect(
        await db.transactionsDao.insertRecurringOccurrence(
          type: TransactionType.expense,
          amountMinor: 50000,
          currencyCode: 'PHP',
          accountId: account.id,
          dueDate: day,
          recurringRuleId: ruleId,
        ),
        isTrue,
      );

      // A plain insert of the same (rule, due date) violates the unique
      // index: the constraint is real at the database level, not just the
      // DAO's INSERT OR IGNORE.
      final duplicate = TransactionsCompanion.insert(
        id: const Uuid().v4(),
        type: TransactionType.expense,
        amountMinor: 50000,
        currencyCode: 'PHP',
        accountId: account.id,
        occurredAt: day,
        recurringRuleId: Value(ruleId),
        dueDate: Value(day),
      );
      await expectLater(
        db.into(db.transactions).insert(duplicate),
        throwsA(isA<Exception>()),
      );

      // ...while a different due date for the same rule still inserts fine.
      expect(
        await db.transactionsDao.insertRecurringOccurrence(
          type: TransactionType.expense,
          amountMinor: 50000,
          currencyCode: 'PHP',
          accountId: account.id,
          dueDate: DateTime(2026, 11, 5),
          recurringRuleId: ruleId,
        ),
        isTrue,
      );
    });

    test('fresh installs create the v9 schema directly', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      await db.select(db.recurringSkippedOccurrences).get();

      final indexes = await db
          .customSelect('PRAGMA index_list(transactions)')
          .get();
      final names = {for (final row in indexes) row.read<String>('name')};
      expect(names, contains('idx_transactions_recurring_rule_due'));

      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), 9);
    });
  });

  group('migration v6 -> v7', () {
    test(
      'preserves v6 data and adds isSubscription defaulting to false',
      () async {
        final db = await openV6Database();
        addTearDown(db.close);

        // v6 data survived the migration; the new flag reads as false.
        final rule = await db.select(db.recurringRules).getSingle();
        expect(rule.name, 'Netflix');
        expect(rule.amountMinor, 14900);
        expect(rule.isSubscription, isFalse);

        // The flag is writable on the migrated row.
        await db.recurringRulesDao.setRuleSubscription(
          rule.id,
          isSubscription: true,
        );
        final flagged = await db.recurringRulesDao.getRule(rule.id);
        expect(flagged!.isSubscription, isTrue);

        // Schema version is stamped at 9.
        final version = await db
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(version.read<int>('user_version'), 9);
      },
    );

    test('fresh installs create the v9 schema directly', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      // The column exists with its default on fresh installs too.
      final accountId = await db.accountsDao.createAccount(
        name: 'Cash',
        type: AccountType.cash,
        currencyCode: 'PHP',
      );
      final ruleId = await db.recurringRulesDao.createRule(
        type: TransactionType.expense,
        amountMinor: 1000,
        currencyCode: 'PHP',
        accountId: accountId,
        frequency: RecurrenceFrequency.monthly,
        startDate: DateTime(2026, 10, 5),
        mode: RecurringMode.autoPost,
      );
      final rule = await db.recurringRulesDao.getRule(ruleId);
      expect(rule!.isSubscription, isFalse);

      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), 9);
    });
  });

  group('migration v7 -> v8', () {
    test(
      'preserves v7 data and creates the goals/debts tables with indexes',
      () async {
        final db = await openV7Database();
        addTearDown(db.close);

        // v7 data survived the migration.
        final account = await db.select(db.accounts).getSingle();
        expect(account.name, 'Cash');

        final transaction = await db.select(db.transactions).getSingle();
        expect(transaction.amountMinor, 11000);
        expect(transaction.payee, 'Bookstore');

        // The four new v8 tables exist and start empty.
        expect(await db.select(db.goals).get(), isEmpty);
        expect(await db.select(db.goalContributions).get(), isEmpty);
        expect(await db.select(db.debts).get(), isEmpty);
        expect(await db.select(db.debtPayments).get(), isEmpty);

        // The v8 foreign-key indexes exist.
        final goalIndexes = await db
            .customSelect('PRAGMA index_list(goal_contributions)')
            .get();
        final goalNames = {
          for (final row in goalIndexes) row.read<String>('name'),
        };
        expect(goalNames, contains('idx_goal_contributions_goal_id'));

        final debtIndexes = await db
            .customSelect('PRAGMA index_list(debt_payments)')
            .get();
        final debtNames = {
          for (final row in debtIndexes) row.read<String>('name'),
        };
        expect(debtNames, contains('idx_debt_payments_debt_id'));

        // The DAOs work against the migrated tables, including the
        // saved-total and remaining-balance aggregates.
        final goalId = await db.goalsDao.createGoal(
          name: 'Trip',
          targetAmountMinor: 200000,
          currencyCode: 'PHP',
        );
        await db.goalsDao.addContribution(
          goalId: goalId,
          amountMinor: 50000,
          date: DateTime(2026, 10, 5),
        );
        final goalViews = await db.goalsDao.watchGoalsWithSaved().first;
        expect(goalViews.single.savedMinor, 50000);

        final debtId = await db.debtsDao.createDebt(
          direction: DebtDirection.lent,
          counterparty: 'Marco',
          amountMinor: 30000,
          currencyCode: 'PHP',
          date: DateTime(2026, 10, 5),
        );
        await db.debtsDao.addPayment(
          debtId: debtId,
          amountMinor: 10000,
          date: DateTime(2026, 10, 6),
        );
        final debtViews = await db.debtsDao.watchDebtsWithRemaining().first;
        expect(debtViews.single.remainingMinor, 20000);

        // Schema version is stamped at 9.
        final version = await db
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(version.read<int>('user_version'), 9);
      },
    );

    test('fresh installs create the v9 schema directly', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      expect(await db.select(db.goals).get(), isEmpty);
      expect(await db.select(db.goalContributions).get(), isEmpty);
      expect(await db.select(db.debts).get(), isEmpty);
      expect(await db.select(db.debtPayments).get(), isEmpty);

      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), 9);
    });
  });

  group('migration v8 -> v9', () {
    test('preserves v8 data and creates the category_learning table', () async {
      final db = await openV8Database();
      addTearDown(db.close);

      // v8 data survived the migration.
      final account = await db.select(db.accounts).getSingle();
      expect(account.name, 'Cash');

      final category = await db.select(db.categories).getSingle();
      expect(category.name, 'Coffee');

      final transaction = await db.select(db.transactions).getSingle();
      expect(transaction.amountMinor, 15000);
      expect(transaction.payee, 'Starbucks');

      // The new v9 table exists and starts empty.
      expect(await db.select(db.categoryLearning).get(), isEmpty);

      // The DAO works against the migrated table.
      await db.categoryLearningDao.recordCorrection(
        keyword: 'starbucks',
        categoryId: category.id,
      );
      expect(
        await db.categoryLearningDao.getCorrectionsForKeyword('starbucks'),
        <String, int>{category.id: 1},
      );

      // Schema version is stamped at 9.
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), 9);
    });

    test('fresh installs create the v9 schema directly', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      expect(await db.select(db.categoryLearning).get(), isEmpty);

      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), 9);
    });
  });
}
