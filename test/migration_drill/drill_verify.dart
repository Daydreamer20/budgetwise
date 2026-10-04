import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/features/accounts/domain/account_balance.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';

import 'drill_data.dart';

/// Tables that did not exist at [fromVersion] and must therefore be empty
/// after the upgrade (the migration creates them, but no historical data
/// could be in them).
List<String> _tablesNewerThan(int fromVersion) {
  final tables = <String>[];
  if (fromVersion < 2) {
    tables.addAll(['accounts', 'categories', 'transactions']);
  }
  if (fromVersion < 3) tables.addAll(['budgets', 'budget_categories']);
  if (fromVersion < 5) tables.add('recurring_rules');
  if (fromVersion < 6) tables.add('recurring_skipped_occurrences');
  if (fromVersion < 8) {
    tables.addAll(['goals', 'goal_contributions', 'debts', 'debt_payments']);
  }
  // The drill always upgrades from below v9.
  tables.add('category_learning');
  return tables;
}

/// Verifies a drill database upgraded from [fromVersion] to
/// [kDrillTargetSchemaVersion] against the pre-migration [expectations]:
///
/// 1. `PRAGMA user_version` is stamped at the target.
/// 2. Row counts match for every table that existed at [fromVersion], and
///    every newer table starts empty.
/// 3. Settings and app_meta are intact.
/// 4. Every account balance recomputed from the ledger (both by the
///    drill's independent implementation and by the domain
///    [AccountBalance.of]) equals the snapshot.
/// 5. Goal saved totals and debt paid totals match (v8+), including the
///    DAOs' SQL aggregates.
/// 6. Recurring occurrence links and skipped occurrences match (v5/v6+).
/// 7. Every FK-ish reference resolves to an existing row.
/// 8. Every schema object the skipped migration steps had to create
///    (tables, columns, indexes) exists.
/// 9. The DAOs work against the migrated schema (learning model write,
///    occurrence idempotency, goal contribution write).
Future<void> verifyDrillMigration({
  required AppDatabase db,
  required int fromVersion,
  required DrillExpectations expectations,
}) async {
  // 1. Target version stamped.
  final versionRow = await db.customSelect('PRAGMA user_version').getSingle();
  expect(
    versionRow.read<int>('user_version'),
    kDrillTargetSchemaVersion,
    reason: 'user_version after migrating from v$fromVersion',
  );

  // 2. Row counts preserved; newer tables start empty.
  for (final entry in expectations.rowCounts.entries) {
    final count = await _tableCount(db, entry.key);
    expect(
      count,
      entry.value,
      reason: 'row count for ${entry.key} (from v$fromVersion)',
    );
  }
  for (final table in _tablesNewerThan(fromVersion)) {
    expect(
      await _tableCount(db, table),
      0,
      reason: '$table starts empty (from v$fromVersion)',
    );
  }

  // 3. Settings and app_meta intact.
  final settingsRows = await db.select(db.settings).get();
  expect(
    {for (final s in settingsRows) s.key: s.valueText},
    expectations.settings,
    reason: 'settings intact (from v$fromVersion)',
  );
  final meta = await db.select(db.appMeta).getSingle();
  expect(meta.schemaVersion, expectations.appMetaSchemaVersion);
  expect(meta.seededDefaults, expectations.appMetaSeededDefaults);
  expect(meta.installId, expectations.appMetaInstallId);

  // Shared typed reads for the checks below.
  final accounts = await db.select(db.accounts).get();
  final categories = await db.select(db.categories).get();
  final typedTransactions = await db.select(db.transactions).get();
  final drillTransactions = await readDrillTransactions(
    db,
    kDrillTargetSchemaVersion,
  );

  // 4. Balances: independent recomputation and the domain implementation
  // both match the pre-migration snapshot.
  for (final account in accounts) {
    final recomputed = drillBalanceMinor(
      accountId: account.id,
      currencyCode: account.currencyCode,
      openingBalanceMinor: account.openingBalanceMinor,
      transactions: drillTransactions,
    );
    expect(
      recomputed,
      expectations.balances[account.id],
      reason: 'drill balance of ${account.name} (from v$fromVersion)',
    );
    final domain = AccountBalance.of(account, typedTransactions);
    expect(
      domain.minorUnits,
      expectations.balances[account.id],
      reason: 'domain balance of ${account.name} (from v$fromVersion)',
    );
  }

  // 5. Goal saved totals and debt paid totals (v8+).
  if (fromVersion >= 8) {
    final saved = <String, int>{};
    for (final c in await db.select(db.goalContributions).get()) {
      saved[c.goalId] = (saved[c.goalId] ?? 0) + c.amountMinor;
    }
    expect(saved, expectations.goalSaved, reason: 'goal saved totals');
    for (final view in await db.goalsDao.watchGoalsWithSaved().first) {
      expect(
        view.savedMinor,
        expectations.goalSaved[view.goal.id],
        reason: 'DAO saved total for goal ${view.goal.name}',
      );
    }
    final paid = <String, int>{};
    for (final p in await db.select(db.debtPayments).get()) {
      paid[p.debtId] = (paid[p.debtId] ?? 0) + p.amountMinor;
    }
    expect(paid, expectations.debtPaid, reason: 'debt paid totals');
    for (final view in await db.debtsDao.watchDebtsWithRemaining().first) {
      final remaining =
          (await db.debtsDao.getDebt(view.debt.id))!.amountMinor -
          expectations.debtPaid[view.debt.id]!;
      expect(
        view.remainingMinor,
        remaining,
        reason: 'DAO remaining for debt ${view.debt.counterparty}',
      );
    }
  }

  // 6. Recurring occurrence links and skipped occurrences.
  if (fromVersion >= 5) {
    final links = <String, String>{};
    final dueDates = <String, DateTime>{};
    for (final t in drillTransactions) {
      if (t.recurringRuleId != null) links[t.id] = t.recurringRuleId!;
      if (t.dueDate != null) dueDates[t.id] = t.dueDate!;
    }
    expect(
      links,
      expectations.recurringLinks,
      reason: 'recurring occurrence links (from v$fromVersion)',
    );
    if (fromVersion >= 6) {
      expect(
        dueDates,
        expectations.recurringDueDates,
        reason: 'occurrence due dates (from v$fromVersion)',
      );
      final skippedRows = await db.select(db.recurringSkippedOccurrences).get();
      expect(
        {
          for (final s in skippedRows)
            '${s.ruleId}|${s.dueDate.toIso8601String()}',
        },
        expectations.skipped,
        reason: 'skipped occurrences (from v$fromVersion)',
      );
    }
  }

  // 7. FK-ish link consistency: every reference resolves.
  final accountIds = {for (final a in accounts) a.id};
  final categoryIds = {for (final c in categories) c.id};
  final transactionIds = {for (final t in typedTransactions) t.id};
  for (final t in typedTransactions) {
    expect(accountIds, contains(t.accountId), reason: 'txn ${t.id} account');
    if (t.toAccountId != null) {
      expect(accountIds, contains(t.toAccountId), reason: 'txn ${t.id} dest');
    }
    if (t.categoryId != null) {
      expect(
        categoryIds,
        contains(t.categoryId),
        reason: 'txn ${t.id} category',
      );
    }
    if (t.splitParentId != null) {
      expect(
        transactionIds,
        contains(t.splitParentId),
        reason: 'txn ${t.id} split parent',
      );
    }
    if (t.refundOfId != null) {
      expect(
        transactionIds,
        contains(t.refundOfId),
        reason: 'txn ${t.id} refund source',
      );
    }
  }
  if (fromVersion >= 3) {
    final budgetIds = {for (final b in await db.select(db.budgets).get()) b.id};
    for (final a in await db.select(db.budgetCategories).get()) {
      expect(budgetIds, contains(a.budgetId), reason: 'allocation budget');
      expect(categoryIds, contains(a.categoryId), reason: 'allocation cat');
    }
  }
  if (fromVersion >= 5) {
    final ruleIds = {
      for (final r in await db.select(db.recurringRules).get()) r.id,
    };
    for (final t in typedTransactions) {
      if (t.recurringRuleId != null) {
        expect(
          ruleIds,
          contains(t.recurringRuleId),
          reason: 'txn ${t.id} recurring rule',
        );
      }
    }
    if (fromVersion >= 6) {
      for (final s in await db.select(db.recurringSkippedOccurrences).get()) {
        expect(ruleIds, contains(s.ruleId), reason: 'skipped rule');
      }
    }
  }
  if (fromVersion >= 8) {
    final goalIds = {for (final g in await db.select(db.goals).get()) g.id};
    for (final g in await db.select(db.goals).get()) {
      if (g.linkedAccountId != null) {
        expect(
          accountIds,
          contains(g.linkedAccountId),
          reason: 'goal ${g.name} account',
        );
      }
    }
    for (final c in await db.select(db.goalContributions).get()) {
      expect(goalIds, contains(c.goalId), reason: 'contribution goal');
      if (c.linkedTransactionId != null) {
        expect(
          transactionIds,
          contains(c.linkedTransactionId),
          reason: 'contribution ${c.id} transaction',
        );
      }
    }
    final debtIds = {for (final d in await db.select(db.debts).get()) d.id};
    for (final p in await db.select(db.debtPayments).get()) {
      expect(debtIds, contains(p.debtId), reason: 'payment debt');
      if (p.linkedTransactionId != null) {
        expect(
          transactionIds,
          contains(p.linkedTransactionId),
          reason: 'payment ${p.id} transaction',
        );
      }
    }
  }

  // 8. Schema objects the skipped migration steps had to create.
  if (fromVersion < 3) {
    await _expectTable(db, 'budgets');
    await _expectTable(db, 'budget_categories');
  }
  if (fromVersion < 4) {
    for (final index in [
      'idx_transactions_occurred_at',
      'idx_transactions_account_id',
      'idx_transactions_category_id',
      'idx_transactions_type',
      'idx_transactions_payee',
    ]) {
      await _expectIndex(db, 'transactions', index);
    }
  }
  if (fromVersion < 5) await _expectTable(db, 'recurring_rules');
  if (fromVersion < 6) {
    await _expectColumn(db, 'transactions', 'due_date');
    await _expectIndex(
      db,
      'transactions',
      'idx_transactions_recurring_rule_due',
    );
    await _expectTable(db, 'recurring_skipped_occurrences');
  }
  if (fromVersion < 7) {
    await _expectColumn(db, 'recurring_rules', 'is_subscription');
  }
  if (fromVersion < 8) {
    await _expectTable(db, 'goals');
    await _expectTable(db, 'goal_contributions');
    await _expectTable(db, 'debts');
    await _expectTable(db, 'debt_payments');
    await _expectIndex(
      db,
      'goal_contributions',
      'idx_goal_contributions_goal_id',
    );
    await _expectIndex(db, 'debt_payments', 'idx_debt_payments_debt_id');
  }
  await _expectTable(db, 'category_learning');

  // 9. The DAOs work against the migrated schema.
  if (fromVersion >= 2) {
    final categoryId = categories.first.id;
    await db.categoryLearningDao.recordCorrection(
      keyword: 'drill',
      categoryId: categoryId,
    );
    expect(
      await db.categoryLearningDao.getCorrectionsForKeyword('drill'),
      <String, int>{categoryId: 1},
      reason: 'learning DAO on migrated schema (from v$fromVersion)',
    );
  }
  if (fromVersion >= 6 && expectations.recurringDueDates.isNotEmpty) {
    final txnId = expectations.recurringDueDates.keys.first;
    final ruleId = expectations.recurringLinks[txnId];
    final dueDate = expectations.recurringDueDates[txnId];
    expect(ruleId, isNotNull, reason: 'seeded occurrence has a rule');
    expect(dueDate, isNotNull, reason: 'seeded occurrence has a due date');
    final matches = typedTransactions.where((t) => t.id == txnId).toList();
    expect(matches, hasLength(1), reason: 'seeded occurrence survived');
    final txn = matches.single;
    // The unique (rule, dueDate) index survived: re-posting loses.
    expect(
      await db.transactionsDao.insertRecurringOccurrence(
        type: txn.type,
        amountMinor: txn.amountMinor,
        currencyCode: txn.currencyCode,
        accountId: txn.accountId,
        dueDate: dueDate!,
        recurringRuleId: ruleId!,
      ),
      isFalse,
      reason: 'occurrence idempotency after migration (from v$fromVersion)',
    );
  }
  if (fromVersion >= 8 && expectations.goalSaved.isNotEmpty) {
    final goalId = expectations.goalSaved.keys.first;
    await db.goalsDao.addContribution(
      goalId: goalId,
      amountMinor: 1000,
      date: DateTime(2026, 10),
    );
    final views = await db.goalsDao.watchGoalsWithSaved().first;
    final view = views.firstWhere((v) => v.goal.id == goalId);
    expect(
      view.savedMinor,
      expectations.goalSaved[goalId]! + 1000,
      reason: 'goal write on migrated schema (from v$fromVersion)',
    );
  }
}

Future<int> _tableCount(AppDatabase db, String table) async {
  final row = await db
      .customSelect('SELECT COUNT(*) AS c FROM $table')
      .getSingle();
  return row.read<int>('c');
}

Future<void> _expectTable(AppDatabase db, String table) async {
  final rows = await db
      .customSelect(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
        variables: [Variable<String>(table)],
      )
      .get();
  expect(rows, isNotEmpty, reason: 'table $table exists');
}

Future<void> _expectColumn(AppDatabase db, String table, String column) async {
  final rows = await db.customSelect('PRAGMA table_info($table)').get();
  final names = {for (final row in rows) row.read<String>('name')};
  expect(names, contains(column), reason: 'column $table.$column exists');
}

Future<void> _expectIndex(AppDatabase db, String table, String index) async {
  final rows = await db.customSelect('PRAGMA index_list($table)').get();
  final names = {for (final row in rows) row.read<String>('name')};
  expect(names, contains(index), reason: 'index $index exists');
}
