import 'package:budgetwise/core/database/app_database.dart';
import 'package:drift/drift.dart';

/// Downgrades a freshly created (current-schema) database to a genuine
/// [version]-shaped database: every table, column, and index newer than
/// [version] is removed, so the on-disk shape matches what a real
/// historical install would have carried.
///
/// The caller seeds data first (through the DAOs, while the full schema
/// still exists), then calls this, then stamps `PRAGMA user_version`, then
/// closes and reopens — the reopen runs the real [MigrationStrategy]
/// upgrade chain. Versions run 1..8; 9 (current) needs no downgrade.
Future<void> downgradeToVersion(AppDatabase setup, int version) async {
  if (version >= 9) return;
  await stripV9Additions(setup);
  if (version >= 8) return;
  await stripV8Additions(setup);
  if (version >= 7) return;
  await stripV7Additions(setup);
  if (version >= 6) return;
  await stripV6Additions(setup);
  if (version >= 5) return;
  await setup.customStatement('DROP TABLE recurring_rules');
  if (version >= 4) return;
  for (final name in [
    'idx_transactions_occurred_at',
    'idx_transactions_account_id',
    'idx_transactions_category_id',
    'idx_transactions_type',
    'idx_transactions_payee',
  ]) {
    await setup.customStatement('DROP INDEX $name');
  }
  if (version >= 3) return;
  await setup.customStatement('DROP TABLE budget_categories');
  await setup.customStatement('DROP TABLE budgets');
  if (version >= 2) return;
  await setup.customStatement('DROP TABLE transactions');
  await setup.customStatement('DROP TABLE categories');
  await setup.customStatement('DROP TABLE accounts');
}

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
