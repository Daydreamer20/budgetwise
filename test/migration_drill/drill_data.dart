import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/budgets.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/debts.dart';
import 'package:budgetwise/core/database/tables/recurring_rules.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/features/accounts/domain/account_balance.dart';
import 'package:drift/drift.dart';

import '../core/database/migration_shapes.dart';

/// The schema version the drill upgrades every seeded database to.
///
/// Pinned by the `drill target tracks the current schema version` test, so
/// a future schema bump fails loudly here until the drill is extended.
const int kDrillTargetSchemaVersion = 9;

/// Tables present at each historical schema version (1..9).
List<String> drillTablesAt(int version) {
  final tables = ['app_meta', 'settings'];
  if (version >= 2) tables.addAll(['accounts', 'categories', 'transactions']);
  if (version >= 3) tables.addAll(['budgets', 'budget_categories']);
  if (version >= 5) tables.add('recurring_rules');
  if (version >= 6) tables.add('recurring_skipped_occurrences');
  if (version >= 8) {
    tables.addAll(['goals', 'goal_contributions', 'debts', 'debt_payments']);
  }
  if (version >= 9) tables.add('category_learning');
  return tables;
}

/// Seeds the full representative drill ledger through the DAOs while the
/// database still has the current (v9) DDL.
///
/// The ledger exercises every table: 5 accounts (one archived, one credit
/// card with limit), 11 categories (two levels), 12 transactions (expenses,
/// income, same- and cross-currency transfers with a fee, a soft-deleted
/// row, a split pair, two posted recurring occurrences), 7 budgets (all
/// scopes and period types, one archived, one inactive), 6 recurring rules
/// (auto-post and ask-first, one subscription, one inactive) plus one
/// skipped occurrence, 2 goals with contributions/withdrawals and a linked
/// transaction, 3 debts with payments (one linked, one closed), 10 settings
/// rows, and category-learning rows.
///
/// The caller then downgrades the database to the target historical shape
/// ([downgradeToVersion]), stamps `PRAGMA user_version`, and reopens it so
/// the real migration chain runs.
Future<void> seedDrillLedger(AppDatabase setup, {required int version}) async {
  await setup
      .into(setup.appMeta)
      .insert(
        AppMetaCompanion(
          id: const Value(1),
          schemaVersion: Value(version),
          seededDefaults: const Value(true),
          installId: const Value('drill-install-001'),
        ),
      );

  const settings = {
    'setup.completed': 'true',
    'setup.defaultCurrency': '"PHP"',
    'setup.monthStartDay': '1',
    'privacy.privacyMode': 'false',
    'ai.receiptScanEnabled': 'true',
    'ai.autoCategorizationEnabled': 'true',
    'ai.nlQuickAddEnabled': 'true',
    'notif.masterEnabled': 'true',
    'lock.enabled': 'false',
    'app.themeMode': '"dark"',
  };
  for (final entry in settings.entries) {
    await setup
        .into(setup.settings)
        .insert(
          SettingsCompanion(
            key: Value(entry.key),
            valueText: Value(entry.value),
          ),
        );
  }

  final cashId = await setup.accountsDao.createAccount(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'PHP',
    openingBalanceMinor: 500000,
    openingDate: DateTime(2026, 9),
  );
  final checkingId = await setup.accountsDao.createAccount(
    name: 'BDO Checking',
    type: AccountType.bank,
    currencyCode: 'PHP',
    openingBalanceMinor: 2500000,
    openingDate: DateTime(2026, 9),
    sortOrder: 1,
  );
  final savingsId = await setup.accountsDao.createAccount(
    name: 'BDO Savings',
    type: AccountType.bank,
    currencyCode: 'USD',
    openingBalanceMinor: 100000,
    openingDate: DateTime(2026, 9),
    sortOrder: 2,
  );
  await setup.accountsDao.createAccount(
    name: 'BDO Credit Card',
    type: AccountType.creditCard,
    currencyCode: 'PHP',
    creditLimitMinor: 5000000,
    billingDay: 15,
    dueDay: 5,
    openingDate: DateTime(2026, 9),
    sortOrder: 3,
  );
  final archivedId = await setup.accountsDao.createAccount(
    name: 'Old Wallet',
    type: AccountType.cash,
    currencyCode: 'PHP',
    openingBalanceMinor: 10000,
    openingDate: DateTime(2026, 9),
    sortOrder: 4,
  );
  await setup.accountsDao.setAccountArchived(archivedId, archived: true);

  final foodId = await setup.categoriesDao.createCategory(
    name: 'Food',
    kind: CategoryKind.expense,
  );
  final restaurantsId = await setup.categoriesDao.createCategory(
    name: 'Restaurants',
    kind: CategoryKind.expense,
    parentId: foodId,
  );
  final groceriesId = await setup.categoriesDao.createCategory(
    name: 'Groceries',
    kind: CategoryKind.expense,
    parentId: foodId,
  );
  final transportId = await setup.categoriesDao.createCategory(
    name: 'Transport',
    kind: CategoryKind.expense,
  );
  final fuelId = await setup.categoriesDao.createCategory(
    name: 'Fuel',
    kind: CategoryKind.expense,
    parentId: transportId,
  );
  final entertainmentId = await setup.categoriesDao.createCategory(
    name: 'Entertainment',
    kind: CategoryKind.expense,
  );
  final streamingId = await setup.categoriesDao.createCategory(
    name: 'Streaming',
    kind: CategoryKind.expense,
    parentId: entertainmentId,
  );
  final housingId = await setup.categoriesDao.createCategory(
    name: 'Housing',
    kind: CategoryKind.expense,
  );
  final utilitiesId = await setup.categoriesDao.createCategory(
    name: 'Utilities',
    kind: CategoryKind.expense,
    parentId: housingId,
  );
  final salaryId = await setup.categoriesDao.createCategory(
    name: 'Salary',
    kind: CategoryKind.income,
  );
  final freelanceId = await setup.categoriesDao.createCategory(
    name: 'Freelance',
    kind: CategoryKind.income,
  );

  await setup.transactionsDao.createTransaction(
    type: TransactionType.expense,
    amountMinor: 15000,
    currencyCode: 'PHP',
    accountId: cashId,
    categoryId: restaurantsId,
    payee: 'Starbucks',
    occurredAt: DateTime(2026, 9, 10),
  );
  await setup.transactionsDao.createTransaction(
    type: TransactionType.expense,
    amountMinor: 235000,
    currencyCode: 'PHP',
    accountId: cashId,
    categoryId: groceriesId,
    occurredAt: DateTime(2026, 9, 11),
  );
  await setup.transactionsDao.createTransaction(
    type: TransactionType.expense,
    amountMinor: 50000,
    currencyCode: 'PHP',
    accountId: checkingId,
    categoryId: fuelId,
    occurredAt: DateTime(2026, 9, 12),
  );
  final salaryTxnId = await setup.transactionsDao.createTransaction(
    type: TransactionType.income,
    amountMinor: 9000000,
    currencyCode: 'PHP',
    accountId: checkingId,
    categoryId: salaryId,
    occurredAt: DateTime(2026, 9),
  );
  await setup.transactionsDao.createTransaction(
    type: TransactionType.income,
    amountMinor: 200000,
    currencyCode: 'USD',
    accountId: savingsId,
    categoryId: freelanceId,
    occurredAt: DateTime(2026, 9, 15),
  );
  final transferId = await setup.transactionsDao.createTransaction(
    type: TransactionType.transfer,
    amountMinor: 200000,
    currencyCode: 'PHP',
    accountId: cashId,
    toAccountId: checkingId,
    occurredAt: DateTime(2026, 9, 14),
  );
  await setup.transactionsDao.createTransaction(
    type: TransactionType.transfer,
    amountMinor: 100000,
    currencyCode: 'PHP',
    accountId: cashId,
    toAccountId: savingsId,
    exchangeRate: '0.017',
    transferFeeMinor: 1000,
    occurredAt: DateTime(2026, 9, 16),
  );
  final deletedId = await setup.transactionsDao.createTransaction(
    type: TransactionType.expense,
    amountMinor: 99999,
    currencyCode: 'PHP',
    accountId: cashId,
    categoryId: transportId,
    occurredAt: DateTime(2026, 9, 13),
  );
  await setup.transactionsDao.softDeleteTransaction(deletedId);
  final splitParentId = await setup.transactionsDao.createTransaction(
    type: TransactionType.expense,
    amountMinor: 120000,
    currencyCode: 'PHP',
    accountId: checkingId,
    categoryId: restaurantsId,
    note: 'Split grocery run',
    occurredAt: DateTime(2026, 9, 17),
  );
  await setup.transactionsDao.createTransaction(
    type: TransactionType.expense,
    amountMinor: 70000,
    currencyCode: 'PHP',
    accountId: checkingId,
    categoryId: groceriesId,
    splitParentId: splitParentId,
    occurredAt: DateTime(2026, 9, 17),
  );

  final netflixId = await setup.recurringRulesDao.createRule(
    name: 'Netflix',
    type: TransactionType.expense,
    amountMinor: 54900,
    currencyCode: 'PHP',
    accountId: checkingId,
    categoryId: streamingId,
    frequency: RecurrenceFrequency.monthly,
    startDate: DateTime(2026, 9, 5),
    mode: RecurringMode.autoPost,
  );
  final meralcoId = await setup.recurringRulesDao.createRule(
    name: 'Meralco',
    type: TransactionType.expense,
    amountMinor: 285000,
    currencyCode: 'PHP',
    accountId: checkingId,
    categoryId: utilitiesId,
    frequency: RecurrenceFrequency.monthly,
    startDate: DateTime(2026, 8, 5),
    mode: RecurringMode.askFirst,
  );
  await setup.recurringRulesDao.createRule(
    name: 'Gym',
    type: TransactionType.expense,
    amountMinor: 150000,
    currencyCode: 'PHP',
    accountId: cashId,
    frequency: RecurrenceFrequency.weekly,
    startDate: DateTime(2026, 9, 7),
    mode: RecurringMode.autoPost,
  );
  await setup.recurringRulesDao.createRule(
    name: 'Salary',
    type: TransactionType.income,
    amountMinor: 9000000,
    currencyCode: 'PHP',
    accountId: checkingId,
    categoryId: salaryId,
    frequency: RecurrenceFrequency.monthly,
    startDate: DateTime(2026, 9),
    mode: RecurringMode.autoPost,
  );
  await setup.recurringRulesDao.createRule(
    name: 'Spotify',
    type: TransactionType.expense,
    amountMinor: 14900,
    currencyCode: 'PHP',
    accountId: checkingId,
    categoryId: streamingId,
    frequency: RecurrenceFrequency.monthly,
    startDate: DateTime(2026, 9, 5),
    mode: RecurringMode.autoPost,
    isSubscription: true,
  );
  await setup.recurringRulesDao.createRule(
    name: 'Old bill',
    type: TransactionType.expense,
    amountMinor: 50000,
    currencyCode: 'PHP',
    accountId: cashId,
    categoryId: transportId,
    frequency: RecurrenceFrequency.monthly,
    startDate: DateTime(2026, 6),
    mode: RecurringMode.autoPost,
    isActive: false,
  );

  await setup.transactionsDao.insertRecurringOccurrence(
    type: TransactionType.expense,
    amountMinor: 54900,
    currencyCode: 'PHP',
    accountId: checkingId,
    categoryId: streamingId,
    payee: 'Netflix',
    dueDate: DateTime(2026, 10, 5),
    recurringRuleId: netflixId,
  );
  await setup.transactionsDao.insertRecurringOccurrence(
    type: TransactionType.expense,
    amountMinor: 285000,
    currencyCode: 'PHP',
    accountId: checkingId,
    categoryId: utilitiesId,
    payee: 'Meralco',
    dueDate: DateTime(2026, 9, 5),
    recurringRuleId: meralcoId,
  );
  await setup.recurringRulesDao.skipOccurrence(
    ruleId: meralcoId,
    dueDate: DateTime(2026, 8, 5),
  );

  await setup.budgetsDao.createBudget(
    name: 'Monthly spending',
    scope: BudgetScope.overall,
    amountMinor: 5000000,
    currencyCode: 'PHP',
    periodType: BudgetPeriodType.monthly,
    anchorStartDate: DateTime(2026, 9),
    rolloverEnabled: true,
  );
  final diningId = await setup.budgetsDao.createBudget(
    name: 'Dining out',
    scope: BudgetScope.category,
    amountMinor: 150000,
    currencyCode: 'PHP',
    periodType: BudgetPeriodType.monthly,
    anchorStartDate: DateTime(2026, 9),
  );
  await setup.budgetsDao.addAllocation(
    budgetId: diningId,
    categoryId: restaurantsId,
    allocatedMinor: 150000,
  );
  final foodBudgetId = await setup.budgetsDao.createBudget(
    name: 'Food',
    scope: BudgetScope.group,
    amountMinor: 800000,
    currencyCode: 'PHP',
    periodType: BudgetPeriodType.monthly,
    anchorStartDate: DateTime(2026, 9),
  );
  await setup.budgetsDao.addAllocation(
    budgetId: foodBudgetId,
    categoryId: foodId,
    allocatedMinor: 300000,
  );
  await setup.budgetsDao.addAllocation(
    budgetId: foodBudgetId,
    categoryId: restaurantsId,
    allocatedMinor: 200000,
  );
  await setup.budgetsDao.addAllocation(
    budgetId: foodBudgetId,
    categoryId: groceriesId,
    allocatedMinor: 300000,
  );
  await setup.budgetsDao.createBudget(
    name: 'Weekly',
    scope: BudgetScope.overall,
    amountMinor: 2000000,
    currencyCode: 'PHP',
    periodType: BudgetPeriodType.weekly,
    anchorStartDate: DateTime(2026, 9, 7),
  );
  await setup.budgetsDao.createBudget(
    name: 'Trip',
    scope: BudgetScope.overall,
    amountMinor: 1000000,
    currencyCode: 'PHP',
    periodType: BudgetPeriodType.custom,
    anchorStartDate: DateTime(2026, 9),
    customEndDate: DateTime(2026, 9, 10),
  );
  final archivedBudgetId = await setup.budgetsDao.createBudget(
    name: 'Archived budget',
    scope: BudgetScope.overall,
    amountMinor: 100000,
    currencyCode: 'PHP',
    periodType: BudgetPeriodType.monthly,
    anchorStartDate: DateTime(2026, 9),
  );
  await setup.budgetsDao.setBudgetArchived(archivedBudgetId, archived: true);
  await setup.budgetsDao.createBudget(
    name: 'Paused budget',
    scope: BudgetScope.overall,
    amountMinor: 500000,
    currencyCode: 'PHP',
    periodType: BudgetPeriodType.monthly,
    anchorStartDate: DateTime(2026, 9),
    isActive: false,
  );

  final goalId = await setup.goalsDao.createGoal(
    name: 'Emergency fund',
    targetAmountMinor: 2000000,
    currencyCode: 'PHP',
    linkedAccountId: checkingId,
  );
  await setup.goalsDao.addContribution(
    goalId: goalId,
    amountMinor: 500000,
    date: DateTime(2026, 7),
    note: 'Initial',
  );
  await setup.goalsDao.addContribution(
    goalId: goalId,
    amountMinor: 500000,
    date: DateTime(2026, 9),
    note: 'Salary link',
    linkedTransactionId: salaryTxnId,
  );
  await setup.goalsDao.addContribution(
    goalId: goalId,
    amountMinor: 250000,
    date: DateTime(2026, 9, 10),
  );
  await setup.goalsDao.addContribution(
    goalId: goalId,
    amountMinor: -100000,
    date: DateTime(2026, 9, 15),
    note: 'Withdrawal',
  );
  await setup.goalsDao.createGoal(
    name: 'Japan trip',
    targetAmountMinor: 1500000,
    currencyCode: 'PHP',
    isArchived: true,
  );

  final debtId = await setup.debtsDao.createDebt(
    direction: DebtDirection.lent,
    counterparty: 'Juan Dela Cruz',
    amountMinor: 800000,
    currencyCode: 'PHP',
    date: DateTime(2026, 8),
  );
  await setup.debtsDao.addPayment(
    debtId: debtId,
    amountMinor: 300000,
    date: DateTime(2026, 9, 5),
    note: 'First repayment',
    linkedTransactionId: transferId,
  );
  await setup.debtsDao.createDebt(
    direction: DebtDirection.borrowed,
    counterparty: 'Maria Santos',
    amountMinor: 500000,
    currencyCode: 'PHP',
    date: DateTime(2026, 8, 15),
  );
  final borrowedId = (await setup.debtsDao.getDebts()).firstWhere(
    (d) => d.counterparty == 'Maria Santos',
  );
  await setup.debtsDao.addPayment(
    debtId: borrowedId.id,
    amountMinor: 100000,
    date: DateTime(2026, 9),
  );
  final closedDebtId = await setup.debtsDao.createDebt(
    direction: DebtDirection.lent,
    counterparty: 'Pedro Reyes',
    amountMinor: 200000,
    currencyCode: 'PHP',
    date: DateTime(2026, 7),
    status: DebtStatus.closed,
  );
  await setup.debtsDao.addPayment(
    debtId: closedDebtId,
    amountMinor: 200000,
    date: DateTime(2026, 8),
  );

  for (var i = 0; i < 5; i++) {
    await setup.categoryLearningDao.recordCorrection(
      keyword: 'starbucks',
      categoryId: restaurantsId,
    );
  }
  for (var i = 0; i < 3; i++) {
    await setup.categoryLearningDao.recordCorrection(
      keyword: 'jollibee',
      categoryId: restaurantsId,
    );
  }
  for (var i = 0; i < 4; i++) {
    await setup.categoryLearningDao.recordCorrection(
      keyword: 'grab',
      categoryId: transportId,
    );
  }
}

/// A raw projection of one `transactions` row, read with explicit SQL so the
/// drill can snapshot databases whose DDL predates columns the generated
/// typed accessors always select (e.g. `due_date` before v6).
class DrillTransaction {
  /// Creates the projection.
  const new({
    required this.id,
    required this.type,
    required this.amountMinor,
    required this.currencyCode,
    required this.accountId,
    this.toAccountId,
    this.categoryId,
    this.exchangeRate,
    this.transferFeeMinor,
    this.recurringRuleId,
    this.dueDate,
    this.splitParentId,
    this.refundOfId,
    this.deletedAt,
  });

  /// Row id.
  final String id;

  /// `textEnum` name: `expense`, `income`, or `transfer`.
  final String type;

  /// Amount in integer minor units.
  final int amountMinor;

  /// ISO currency code of the amount.
  final String currencyCode;

  /// Source account id.
  final String accountId;

  /// Destination account id for transfers.
  final String? toAccountId;

  /// Category id, when set.
  final String? categoryId;

  /// Decimal-string rate for cross-currency transfers.
  final String? exchangeRate;

  /// Transfer fee in source-currency minor units.
  final int? transferFeeMinor;

  /// Recurring rule this occurrence was posted for, when any.
  final String? recurringRuleId;

  /// Schedule date of a posted occurrence (v6+ only).
  final DateTime? dueDate;

  /// Parent transaction id for split children.
  final String? splitParentId;

  /// Original transaction id for refunds.
  final String? refundOfId;

  /// Soft-delete timestamp; null means live.
  final DateTime? deletedAt;
}

/// Reads every `transactions` row with an explicit column list so the read
/// works on every historical shape ([version] controls whether `due_date`
/// is selected).
Future<List<DrillTransaction>> readDrillTransactions(
  AppDatabase db,
  int version,
) async {
  final dueDateSelect = version >= 6 ? ', due_date' : '';
  final rows = await db
      .customSelect(
        'SELECT id, type, amount_minor, currency_code, account_id, '
        'to_account_id, category_id, exchange_rate, transfer_fee_minor, '
        'recurring_rule_id$dueDateSelect, split_parent_id, refund_of_id, '
        'deleted_at FROM transactions',
      )
      .get();
  return [
    for (final row in rows)
      DrillTransaction(
        id: row.read<String>('id'),
        type: row.read<String>('type'),
        amountMinor: row.read<int>('amount_minor'),
        currencyCode: row.read<String>('currency_code'),
        accountId: row.read<String>('account_id'),
        toAccountId: row.readNullable<String>('to_account_id'),
        categoryId: row.readNullable<String>('category_id'),
        exchangeRate: row.readNullable<String>('exchange_rate'),
        transferFeeMinor: row.readNullable<int>('transfer_fee_minor'),
        recurringRuleId: row.readNullable<String>('recurring_rule_id'),
        dueDate: version >= 6 ? _readDateTimeOrNull(db, row, 'due_date') : null,
        splitParentId: row.readNullable<String>('split_parent_id'),
        refundOfId: row.readNullable<String>('refund_of_id'),
        deletedAt: _readDateTimeOrNull(db, row, 'deleted_at'),
      ),
  ];
}

/// Reads a nullable DateTime column through drift's own type mapping, so
/// the conversion matches exactly what the generated code does.
DateTime? _readDateTimeOrNull(AppDatabase db, QueryRow row, String column) {
  final raw = row.readNullable<int>(column);
  if (raw == null) return null;
  return db.typeMapping.read(DriftSqlType.dateTime, raw);
}

/// Independently recomputes an account balance from raw ledger rows.
///
/// This intentionally duplicates the leg rules of [AccountBalance.of] (see
/// `lib/features/accounts/domain/account_balance.dart`) so the drill
/// cross-checks the domain implementation against a second implementation:
/// the pre-migration snapshot and both post-migration computations must
/// all agree.
int drillBalanceMinor({
  required String accountId,
  required String currencyCode,
  required int openingBalanceMinor,
  required List<DrillTransaction> transactions,
}) {
  var total = openingBalanceMinor;
  for (final t in transactions) {
    if (t.deletedAt != null) continue;
    if (t.accountId == accountId) {
      switch (t.type) {
        case 'expense':
          total -= t.amountMinor;
        case 'income':
          total += t.amountMinor;
        case 'transfer':
          total -= t.amountMinor + (t.transferFeeMinor ?? 0);
      }
    }
    if (t.type == 'transfer' && t.toAccountId == accountId) {
      total += t.currencyCode == currencyCode
          ? t.amountMinor
          : AccountBalance.convertMinorUnits(t.amountMinor, t.exchangeRate!);
    }
  }
  return total;
}

/// Everything the migration must preserve, snapshotted from the
/// [version]-shaped database before the upgrade runs.
class DrillExpectations {
  /// Creates the snapshot.
  const new({
    required this.version,
    required this.rowCounts,
    required this.balances,
    required this.settings,
    required this.appMetaSchemaVersion,
    required this.appMetaSeededDefaults,
    required this.appMetaInstallId,
    required this.goalSaved,
    required this.debtPaid,
    required this.recurringLinks,
    required this.recurringDueDates,
    required this.skipped,
  });

  /// Historical schema version the snapshot was taken at.
  final int version;

  /// Table name -> row count, for every table present at [version].
  final Map<String, int> rowCounts;

  /// Account id -> balance in minor units, recomputed from the ledger.
  final Map<String, int> balances;

  /// Settings key -> raw valueText.
  final Map<String, String> settings;

  /// app_meta row fields.
  final int appMetaSchemaVersion;

  /// app_meta row fields.
  final bool appMetaSeededDefaults;

  /// app_meta row fields.
  final String appMetaInstallId;

  /// Goal id -> sum of contribution amounts (v8+).
  final Map<String, int> goalSaved;

  /// Debt id -> sum of payment amounts (v8+).
  final Map<String, int> debtPaid;

  /// Transaction id -> recurring rule id for posted occurrences (v5+).
  final Map<String, String> recurringLinks;

  /// Transaction id -> occurrence due date (v6+).
  final Map<String, DateTime> recurringDueDates;

  /// `'ruleId|isoDate'` for every skipped occurrence (v6+).
  final Set<String> skipped;
}

/// Snapshots [DrillExpectations] from the [version]-shaped [setup] database
/// (after downgrade, before the migration runs).
Future<DrillExpectations> snapshotExpectations(
  AppDatabase setup,
  int version,
) async {
  final rowCounts = <String, int>{};
  for (final table in drillTablesAt(version)) {
    final row = await setup
        .customSelect('SELECT COUNT(*) AS c FROM $table')
        .getSingle();
    rowCounts[table] = row.read<int>('c');
  }

  final transactions = version >= 2
      ? await readDrillTransactions(setup, version)
      : <DrillTransaction>[];
  final balances = <String, int>{};
  if (version >= 2) {
    for (final account in await setup.select(setup.accounts).get()) {
      balances[account.id] = drillBalanceMinor(
        accountId: account.id,
        currencyCode: account.currencyCode,
        openingBalanceMinor: account.openingBalanceMinor,
        transactions: transactions,
      );
    }
  }

  final settings = <String, String>{
    for (final s in await setup.select(setup.settings).get())
      s.key: s.valueText,
  };
  final meta = await setup.select(setup.appMeta).getSingle();

  final goalSaved = <String, int>{};
  final debtPaid = <String, int>{};
  if (version >= 8) {
    for (final c in await setup.select(setup.goalContributions).get()) {
      goalSaved[c.goalId] = (goalSaved[c.goalId] ?? 0) + c.amountMinor;
    }
    for (final p in await setup.select(setup.debtPayments).get()) {
      debtPaid[p.debtId] = (debtPaid[p.debtId] ?? 0) + p.amountMinor;
    }
  }

  final recurringLinks = <String, String>{};
  final recurringDueDates = <String, DateTime>{};
  if (version >= 5) {
    for (final t in transactions) {
      if (t.recurringRuleId != null) {
        recurringLinks[t.id] = t.recurringRuleId!;
      }
      if (version >= 6 && t.dueDate != null) {
        recurringDueDates[t.id] = t.dueDate!;
      }
    }
  }

  final skipped = <String>{};
  if (version >= 6) {
    for (final s
        in await setup.select(setup.recurringSkippedOccurrences).get()) {
      skipped.add('${s.ruleId}|${s.dueDate.toIso8601String()}');
    }
  }

  return DrillExpectations(
    version: version,
    rowCounts: rowCounts,
    balances: balances,
    settings: settings,
    appMetaSchemaVersion: meta.schemaVersion,
    appMetaSeededDefaults: meta.seededDefaults,
    appMetaInstallId: meta.installId,
    goalSaved: goalSaved,
    debtPaid: debtPaid,
    recurringLinks: recurringLinks,
    recurringDueDates: recurringDueDates,
    skipped: skipped,
  );
}
