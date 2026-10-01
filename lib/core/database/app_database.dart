import 'package:budgetwise/core/database/daos/accounts_dao.dart';
import 'package:budgetwise/core/database/daos/budgets_dao.dart';
import 'package:budgetwise/core/database/daos/categories_dao.dart';
import 'package:budgetwise/core/database/daos/recurring_rules_dao.dart';
import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/database/daos/settings_dao.dart';
import 'package:budgetwise/core/database/daos/transactions_dao.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/app_meta.dart';
import 'package:budgetwise/core/database/tables/budgets.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/recurring_rules.dart';
import 'package:budgetwise/core/database/tables/settings.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

/// The Drift database for BudgetWise (SQLite, offline-first).
///
/// v1 schema: [AppMeta] + [Settings].
/// v2 schema: + [Accounts], [Categories], [Transactions].
/// v3 schema: + [Budgets], [BudgetCategories].
/// v4 schema: + report indexes on [Transactions]
/// ([Transactions.occurredAt], `accountId`, `categoryId`, `type`, `payee`).
/// v5 schema: + [RecurringRules].
/// Every schema change bumps [schemaVersion] and gets a tested [migration]
/// step.
@DriftDatabase(
  tables: [
    AppMeta,
    Settings,
    Accounts,
    Categories,
    Transactions,
    Budgets,
    BudgetCategories,
    RecurringRules,
  ],
  daos: [
    AccountsDao,
    CategoriesDao,
    TransactionsDao,
    SettingsDao,
    BudgetsDao,
    ReportsDao,
    RecurringRulesDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  /// Creates the database on the given query executor.
  ///
  /// The parameter is named `e` to match the generated `_$AppDatabase`
  /// constructor. In tests, pass a [DatabaseConnection] backed by
  /// `NativeDatabase.memory()`.
  new(super.e);

  /// Opens the production database file on the device.
  factory open() {
    return AppDatabase(driftDatabase(name: 'budgetwise'));
  }

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (m) => m.createAll(),
      onUpgrade: (m, from, to) async {
        if (from < 2) {
          await m.createTable(accounts);
          await m.createTable(categories);
          await m.createTable(transactions);
        }
        if (from < 3) {
          await m.createTable(budgets);
          await m.createTable(budgetCategories);
        }
        if (from < 4) {
          // v4 adds the report indexes declared via @TableIndex on
          // [Transactions]; create them explicitly for existing databases.
          // (Fresh installs get them via m.createAll().)
          await m.createIndex(idxTransactionsOccurredAt);
          await m.createIndex(idxTransactionsAccountId);
          await m.createIndex(idxTransactionsCategoryId);
          await m.createIndex(idxTransactionsType);
          await m.createIndex(idxTransactionsPayee);
        }
        if (from < 5) {
          await m.createTable(recurringRules);
        }
      },
    );
  }
}
