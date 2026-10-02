import 'package:budgetwise/core/database/daos/accounts_dao.dart';
import 'package:budgetwise/core/database/daos/budgets_dao.dart';
import 'package:budgetwise/core/database/daos/categories_dao.dart';
import 'package:budgetwise/core/database/daos/category_learning_dao.dart';
import 'package:budgetwise/core/database/daos/debts_dao.dart';
import 'package:budgetwise/core/database/daos/goals_dao.dart';
import 'package:budgetwise/core/database/daos/recurring_rules_dao.dart';
import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/database/daos/settings_dao.dart';
import 'package:budgetwise/core/database/daos/transactions_dao.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/app_meta.dart';
import 'package:budgetwise/core/database/tables/budgets.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/category_learning.dart';
import 'package:budgetwise/core/database/tables/debts.dart';
import 'package:budgetwise/core/database/tables/goals.dart';
import 'package:budgetwise/core/database/tables/recurring_rules.dart';
import 'package:budgetwise/core/database/tables/recurring_skipped_occurrences.dart';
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
/// v6 schema: + [Transactions.dueDate] + the unique
/// ([Transactions.recurringRuleId], [Transactions.dueDate]) index
/// + [RecurringSkippedOccurrences].
/// v7 schema: + [RecurringRules.isSubscription] (default false).
/// v8 schema: + [Goals], [GoalContributions] (with the
/// ([GoalContributions.goalId]) index), [Debts], [DebtPayments] (with the
/// ([DebtPayments.debtId]) index).
/// v9 schema: + [CategoryLearning] (the auto-categorization frequency
/// model; composite PK (keyword, categoryId)).
/// Every schema change bumps [schemaVersion] and gets a tested [migration]
/// step.
@DriftDatabase(
  tables: [
    AppMeta,
    Settings,
    Accounts,
    Categories,
    CategoryLearning,
    Transactions,
    Budgets,
    BudgetCategories,
    RecurringRules,
    RecurringSkippedOccurrences,
    Goals,
    GoalContributions,
    Debts,
    DebtPayments,
  ],
  daos: [
    AccountsDao,
    CategoriesDao,
    CategoryLearningDao,
    TransactionsDao,
    SettingsDao,
    BudgetsDao,
    ReportsDao,
    RecurringRulesDao,
    GoalsDao,
    DebtsDao,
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
  int get schemaVersion => 9;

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
        if (from < 6) {
          // v6 adds Transactions.dueDate plus the unique
          // (recurringRuleId, dueDate) index the recurring engine's
          // idempotency rests on, and the RecurringSkippedOccurrences
          // table for dismissed ask-first occurrences. (Fresh installs
          // get all of this via m.createAll().)
          if (from >= 2) {
            // The transactions table already exists on disk without
            // dueDate. (When from < 2, the from<2 step above just created
            // it with the current DDL, which already includes the
            // column.) The new column is nullable, so existing rows
            // migrate as NULL and can never violate the unique index
            // (SQLite treats NULLs as distinct).
            await m.addColumn(transactions, transactions.dueDate);
          }
          await m.createIndex(idxTransactionsRecurringRuleDue);
          await m.createTable(recurringSkippedOccurrences);
        }
        if (from < 7) {
          // v7 adds RecurringRules.isSubscription (default false), the
          // flag the subscriptions view filters on. When from < 5 the
          // from<5 step above just created the table with the current
          // DDL, which already includes the column. Existing rows get
          // the default (false) — nobody is silently subscribed.
          if (from >= 5) {
            await m.addColumn(recurringRules, recurringRules.isSubscription);
          }
        }
        if (from < 8) {
          // v8 adds the goals and debts tables (Phase 5, Task 1). All
          // four tables are new, so no from-guard is needed: no older
          // schema ever had them. Fresh installs get everything via
          // m.createAll(). The @TableIndex indexes on the two child
          // tables are created explicitly for existing databases.
          await m.createTable(goals);
          await m.createTable(goalContributions);
          await m.createTable(debts);
          await m.createTable(debtPayments);
          await m.createIndex(idxGoalContributionsGoalId);
          await m.createIndex(idxDebtPaymentsDebtId);
        }
        if (from < 9) {
          // v9 adds the CategoryLearning table (Phase 8, Task 2): the
          // on-device frequency model for auto-categorization. Brand new,
          // so no from-guard is needed; fresh installs get it via
          // m.createAll(). Starts empty — learning begins on-device.
          await m.createTable(categoryLearning);
        }
      },
    );
  }
}
