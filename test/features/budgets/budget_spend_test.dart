import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/budgets.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/budgets/data/budget_spend.dart';
import 'package:budgetwise/features/budgets/data/budgets_providers.dart';
import 'package:budgetwise/features/budgets/domain/budget_periods.dart';
import 'package:budgetwise/features/budgets/domain/budget_progress.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

Budget _budget({
  String id = 'b1',
  BudgetScope scope = BudgetScope.overall,
  int amountMinor = 30000,
  String currencyCode = 'USD',
  BudgetPeriodType periodType = BudgetPeriodType.monthly,
  DateTime? anchorStartDate,
  DateTime? customEndDate,
  bool rolloverEnabled = false,
}) {
  final now = DateTime.now();
  return Budget(
    id: id,
    scope: scope,
    amountMinor: amountMinor,
    currencyCode: currencyCode,
    periodType: periodType,
    anchorStartDate: anchorStartDate ?? dateOnly(now),
    customEndDate: customEndDate,
    rolloverEnabled: rolloverEnabled,
    isActive: true,
    isArchived: false,
    createdAt: now,
    updatedAt: now,
  );
}

Transaction _expense({
  String id = 't1',
  int amountMinor = 1000,
  DateTime? occurredAt,
  String currencyCode = 'USD',
  String? categoryId,
}) {
  final now = DateTime.now();
  return Transaction(
    id: id,
    type: TransactionType.expense,
    amountMinor: amountMinor,
    currencyCode: currencyCode,
    accountId: 'a1',
    occurredAt: occurredAt ?? dateOnly(now),
    categoryId: categoryId,
    createdAt: now,
    updatedAt: now,
  );
}

BudgetProgress _progress({
  required int amountMinor,
  required int spentMinor,
  required DateTime today,
}) {
  return BudgetProgressCalculator.calculate(
    BudgetProgressInput(
      amountMinor: amountMinor,
      period: DatePeriod(
        start: DateTime(2026, 10),
        end: DateTime(2026, 10, 31),
      ),
      today: today,
      totalSpentMinor: spentMinor,
    ),
  );
}

void main() {
  group('previousBudgetPeriod', () {
    test('monthly steps back one month-start-day month', () {
      final previous = previousBudgetPeriod(
        BudgetPeriodInput(
          periodType: BudgetPeriodType.monthly,
          anchorStartDate: DateTime(2026, 10, 15),
        ),
      );
      expect(previous.start, DateTime(2026, 9));
      expect(previous.end, DateTime(2026, 9, 30));
    });

    test('monthly respects a non-1 month-start day', () {
      // Anchor 2026-10-15 with month-start day 15 → canonical Oct 15–Nov 14
      // (the 15th starts a new period), so the previous is Sep 15–Oct 14.
      final previous = previousBudgetPeriod(
        BudgetPeriodInput(
          periodType: BudgetPeriodType.monthly,
          anchorStartDate: DateTime(2026, 10, 15),
          monthStartDay: 15,
        ),
      );
      expect(previous.start, DateTime(2026, 9, 15));
      expect(previous.end, DateTime(2026, 10, 14));
    });

    test('weekly steps back exactly 7 days, preserving the anchor rhythm', () {
      final previous = previousBudgetPeriod(
        BudgetPeriodInput(
          periodType: BudgetPeriodType.weekly,
          anchorStartDate: DateTime(2026, 10),
        ),
      );
      expect(previous.start, DateTime(2026, 9, 24));
      expect(previous.end, DateTime(2026, 9, 30));
      expect(previous.dayCount, 7);
    });

    test('custom steps back by its own day count', () {
      final previous = previousBudgetPeriod(
        BudgetPeriodInput(
          periodType: BudgetPeriodType.custom,
          anchorStartDate: DateTime(2026, 10),
          customEndDate: DateTime(2026, 10, 10),
        ),
      );
      expect(previous.start, DateTime(2026, 9, 21));
      expect(previous.end, DateTime(2026, 9, 30));
      expect(previous.dayCount, 10);
    });

    test('walking back 6 months lands on contiguous windows', () {
      var input = BudgetPeriodInput(
        periodType: BudgetPeriodType.monthly,
        anchorStartDate: DateTime(2026, 10, 15),
      );
      var expectedStart = DateTime(2026, 9);
      for (var i = 0; i < 6; i++) {
        final previous = previousBudgetPeriod(input);
        expect(previous.start, expectedStart);
        expect(
          previous.end,
          DateTime(expectedStart.year, expectedStart.month + 1, 0),
        );
        input = BudgetPeriodInput(
          periodType: BudgetPeriodType.monthly,
          anchorStartDate: previous.start,
        );
        expectedStart = DateTime(expectedStart.year, expectedStart.month - 1);
      }
    });
  });

  group('budgetHealth', () {
    test('is over when the budget is overspent', () {
      final progress = _progress(
        amountMinor: 10000,
        spentMinor: 12000,
        today: DateTime(2026, 10, 15),
      );
      expect(progress.overBudget, isTrue);
      expect(budgetHealth(progress), BudgetHealth.over);
    });

    test('warns at exactly 80% used even when pacing is fine', () {
      // 25 days elapsed of 31: expected = 10000*25/31 = 8065 > 8000 spent,
      // so pacing is ahead — the warning comes from the 8000 bps rule alone.
      final progress = _progress(
        amountMinor: 10000,
        spentMinor: 8000,
        today: DateTime(2026, 10, 25),
      );
      expect(progress.percentUsedBasisPoints, 8000);
      expect(progress.pacing, BudgetPacing.ahead);
      expect(budgetHealth(progress), BudgetHealth.warning);
    });

    test('warns when pacing is behind while still within budget', () {
      // 2 days elapsed of 31: expected = 31000*2/31 = 2000 < 2500 spent,
      // but only ~8% of the budget is used.
      final progress = _progress(
        amountMinor: 31000,
        spentMinor: 2500,
        today: DateTime(2026, 10, 2),
      );
      expect(progress.pacing, BudgetPacing.behind);
      expect(progress.percentUsedBasisPoints < 8000, isTrue);
      expect(budgetHealth(progress), BudgetHealth.warning);
    });

    test('is on track when under budget and on pace', () {
      final progress = _progress(
        amountMinor: 10000,
        spentMinor: 1000,
        today: DateTime(2026, 10, 25),
      );
      expect(progress.overBudget, isFalse);
      expect(budgetHealth(progress), BudgetHealth.onTrack);
    });
  });

  group('aggregateBudgetSpend', () {
    test('sums spend in the canonical period and drops other currencies', () {
      final today = dateOnly(DateTime.now());
      final spec = BudgetSpendSpec.forBudget(_budget(), monthStartDay: 1);
      // Previous displayed period is periods[5] (periods[0] is the unseen
      // carry seed, periods[6] the canonical one).
      final previousStart = spec.periods[5].start;
      final aggregate = aggregateBudgetSpend(
        spec: spec,
        transactions: [
          _expense(amountMinor: 5000, occurredAt: today),
          _expense(id: 't2', amountMinor: 7000, occurredAt: previousStart),
          _expense(
            id: 't3',
            amountMinor: 9000,
            occurredAt: today,
            currencyCode: 'EUR',
          ),
        ],
        allocatedByCategoryMinor: const {},
        today: today,
      );

      expect(aggregate.progress.spentMinor, 5000);
      expect(aggregate.progress.effectiveBudgetMinor, 30000);
      expect(aggregate.history, hasLength(budgetHistoryDepth));
      expect(aggregate.history[4].spentMinor, 7000);
      expect(aggregate.history[4].effectiveMinor, 30000);
    });

    test('chains rollover carry oldest to newest, including overspend', () {
      final today = dateOnly(DateTime.now());
      final spec = BudgetSpendSpec.forBudget(
        _budget(amountMinor: 10000, rolloverEnabled: true),
        monthStartDay: 1,
      );
      DateTime at(int periodIndex) => spec.periods[periodIndex].start;
      final aggregate = aggregateBudgetSpend(
        spec: spec,
        transactions: [
          _expense(id: 's0', amountMinor: 3000, occurredAt: at(0)),
          _expense(id: 's1', amountMinor: 17000, occurredAt: at(1)),
          _expense(id: 's2', amountMinor: 4000, occurredAt: at(2)),
          _expense(id: 's3', amountMinor: 20000, occurredAt: at(3)),
          _expense(id: 's4', occurredAt: at(4)),
          _expense(id: 's5', amountMinor: 15000, occurredAt: at(5)),
          _expense(id: 's6', amountMinor: 2500, occurredAt: at(6)),
        ],
        allocatedByCategoryMinor: const {},
        today: today,
      );

      // Seed: 10000 + 0 - 3000 = 7000 carried out.
      // periods[1]: 10000 + 7000 - 17000 = 0 carried out.
      // periods[2]: 10000 + 0 - 4000 = 6000 carried out.
      // periods[3]: 10000 + 6000 - 20000 = -4000 carried out (overspend).
      final overspent = aggregate.history[2];
      expect(overspent.carryInMinor, 6000);
      expect(overspent.effectiveMinor, 16000);
      expect(overspent.spentMinor, 20000);
      expect(overspent.overBudget, isTrue);
      expect(overspent.remainingMinor, -4000);

      // periods[4]: negative carry shrinks the effective budget.
      final afterOverspend = aggregate.history[3];
      expect(afterOverspend.carryInMinor, -4000);
      expect(afterOverspend.effectiveMinor, 6000);

      // Canonical: periods[5] carried out 0, so no carry-in.
      expect(aggregate.progress.carryInMinor, 0);
      expect(aggregate.progress.effectiveBudgetMinor, 10000);
      expect(aggregate.progress.spentMinor, 2500);
    });

    test('without rollover every carry-in is zero', () {
      final today = dateOnly(DateTime.now());
      final spec = BudgetSpendSpec.forBudget(
        _budget(amountMinor: 10000),
        monthStartDay: 1,
      );
      DateTime at(int periodIndex) => spec.periods[periodIndex].start;
      final aggregate = aggregateBudgetSpend(
        spec: spec,
        transactions: [
          _expense(id: 's0', amountMinor: 3000, occurredAt: at(0)),
          _expense(id: 's6', amountMinor: 2500, occurredAt: at(6)),
        ],
        allocatedByCategoryMinor: const {},
        today: today,
      );

      for (final entry in aggregate.history) {
        expect(entry.carryInMinor, 0);
        expect(entry.effectiveMinor, 10000);
      }
      expect(aggregate.progress.carryInMinor, 0);
      expect(aggregate.progress.effectiveBudgetMinor, 10000);
    });

    test('scoped budgets match exact category ids only', () {
      final today = dateOnly(DateTime.now());
      final spec = BudgetSpendSpec.forBudget(
        _budget(scope: BudgetScope.category, amountMinor: 20000),
        monthStartDay: 1,
      );
      final aggregate = aggregateBudgetSpend(
        spec: spec,
        transactions: [
          _expense(amountMinor: 5000, categoryId: 'c1'),
          // Not an allocated category: excluded.
          _expense(id: 't2', amountMinor: 3000, categoryId: 'c3'),
          // Allocated but wrong currency: excluded.
          _expense(
            id: 't3',
            amountMinor: 4000,
            categoryId: 'c1',
            currencyCode: 'EUR',
          ),
        ],
        allocatedByCategoryMinor: const {'c1': 12000, 'c2': 8000},
        today: today,
      );

      expect(aggregate.progress.spentMinor, 5000);
      final lines = {
        for (final line in aggregate.progress.categoryProgress)
          line.categoryId: line,
      };
      expect(lines['c1']!.spentMinor, 5000);
      expect(lines['c1']!.allocatedMinor, 12000);
      expect(lines['c2']!.spentMinor, 0);
      expect(lines['c1']!.overBudget, isFalse);
    });
  });

  group('budgetViewProvider', () {
    testWidgets('aggregate matches an independent brute-force recomputation', (
      tester,
    ) async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final today = dateOnly(DateTime.now());

      final accountId = await db.accountsDao.createAccount(
        name: 'Cash',
        type: AccountType.cash,
        currencyCode: 'USD',
      );
      final categoryId = await db.categoriesDao.createCategory(
        name: 'Food',
        kind: CategoryKind.expense,
      );
      final budgetId = await db.budgetsDao.createBudget(
        name: 'Monthly',
        scope: BudgetScope.overall,
        amountMinor: 100000,
        currencyCode: 'USD',
        periodType: BudgetPeriodType.monthly,
        anchorStartDate: today,
        rolloverEnabled: true,
      );
      // One-shot read: `.first` on a drift watch stream wedges the widget-test
      // fake-async loop after cancel, so the independent recomputation below
      // uses the plain future read instead.
      final row = await db.budgetsDao.getBudget(budgetId);
      final spec = BudgetSpendSpec.forBudget(row!, monthStartDay: 1);

      // (minor units, period index, currency): independent fixture ledger.
      final ledger = <({int minor, int period, String currency})>[
        (minor: 12000, period: 6, currency: 'USD'),
        (minor: 8000, period: 5, currency: 'USD'),
        (minor: 5000, period: 4, currency: 'USD'),
        (minor: 2000, period: 0, currency: 'USD'),
        // Outside the watched window: ignored.
        // Cross-currency: ignored.
        (minor: 7000, period: 6, currency: 'EUR'),
      ];
      for (var i = 0; i < ledger.length; i++) {
        final entry = ledger[i];
        await db.transactionsDao.createTransaction(
          type: TransactionType.expense,
          amountMinor: entry.minor,
          currencyCode: entry.currency,
          accountId: accountId,
          occurredAt: spec.periods[entry.period].start,
          categoryId: categoryId,
        );
      }
      // One transaction fully outside the window.
      await db.transactionsDao.createTransaction(
        type: TransactionType.expense,
        amountMinor: 99999,
        currencyCode: 'USD',
        accountId: accountId,
        occurredAt: spec.queryStart.subtract(const Duration(days: 5)),
        categoryId: categoryId,
      );

      BudgetView? captured;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: Consumer(
            builder: (context, ref, _) {
              captured = ref.watch(budgetViewProvider(budgetId)).value;
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      final view = captured;
      expect(view, isNotNull);
      expect(view!.budget.id, budgetId);

      // Independent brute force: no shared code with aggregateBudgetSpend.
      int bruteSpent(int periodIndex) {
        var sum = 0;
        for (final entry in ledger) {
          if (entry.currency != 'USD') continue;
          if (entry.period != periodIndex) continue;
          sum += entry.minor;
        }
        return sum;
      }

      // Carry chain oldest → newest over all 7 periods.
      final bruteEffective = <int>[];
      final bruteCarryIn = <int>[];
      var carry = 0;
      for (var i = 0; i < spec.periods.length; i++) {
        bruteCarryIn.add(carry);
        final effective = 100000 + carry;
        bruteEffective.add(effective);
        carry = effective - bruteSpent(i);
      }

      int bruteBps(int spent, int effective) =>
          (2 * spent * 10000 + effective) ~/ (2 * effective);

      expect(view.aggregate.progress.spentMinor, bruteSpent(6));
      expect(view.aggregate.progress.carryInMinor, bruteCarryIn[6]);
      expect(view.aggregate.progress.effectiveBudgetMinor, bruteEffective[6]);
      expect(
        view.aggregate.progress.percentUsedBasisPoints,
        bruteBps(bruteSpent(6), bruteEffective[6]),
      );
      expect(view.aggregate.history, hasLength(budgetHistoryDepth));
      for (var h = 0; h < budgetHistoryDepth; h++) {
        final periodIndex = h + 1; // history skips the unseen seed period
        final entry = view.aggregate.history[h];
        expect(entry.spentMinor, bruteSpent(periodIndex));
        expect(entry.carryInMinor, bruteCarryIn[periodIndex]);
        expect(entry.effectiveMinor, bruteEffective[periodIndex]);
      }

      await tester.pumpWidget(Container());
      await tester.pump(const Duration(milliseconds: 10));
    });
  });
}
