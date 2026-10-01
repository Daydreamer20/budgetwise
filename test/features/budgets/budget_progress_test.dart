import 'dart:math';

import 'package:budgetwise/core/database/tables/budgets.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/budgets/domain/budget_periods.dart';
import 'package:budgetwise/features/budgets/domain/budget_progress.dart';
import 'package:flutter_test/flutter_test.dart';

BudgetProgress _calc({
  required DatePeriod period,
  required DateTime today,
  int amountMinor = 100000,
  int carryInMinor = 0,
  BudgetScope scope = BudgetScope.overall,
  int? totalSpentMinor,
  List<int>? dailySpendMinor,
  Map<String, int> spentByCategoryMinor = const <String, int>{},
  Map<String, int> allocatedByCategoryMinor = const <String, int>{},
}) {
  return BudgetProgressCalculator.calculate(
    BudgetProgressInput(
      amountMinor: amountMinor,
      period: period,
      today: today,
      carryInMinor: carryInMinor,
      scope: scope,
      totalSpentMinor: totalSpentMinor,
      dailySpendMinor: dailySpendMinor,
      spentByCategoryMinor: spentByCategoryMinor,
      allocatedByCategoryMinor: allocatedByCategoryMinor,
    ),
  );
}

DatePeriod _oct2026() =>
    DatePeriod(start: DateTime(2026, 10), end: DateTime(2026, 10, 31));

/// Index of [date] within [period] (0-based from the period start).
int _dayIndex(DatePeriod period, DateTime date) =>
    DatePeriod(start: period.start, end: dateOnly(date)).dayCount - 1;

void main() {
  group('spend sources', () {
    test('accepts a single total spent', () {
      final p = _calc(
        period: _oct2026(),
        today: DateTime(2026, 10, 15),
        totalSpentMinor: 42000,
      );
      expect(p.spentMinor, 42000);
      expect(p.effectiveBudgetMinor, 100000);
      expect(p.remainingMinor, 58000);
    });

    test('accepts a per-day spend list', () {
      final daily = List<int>.filled(31, 0)
        ..[0] = 1000
        ..[14] = 2000
        ..[30] = 3000;
      final p = _calc(
        period: _oct2026(),
        today: DateTime(2026, 10, 31),
        dailySpendMinor: daily,
      );
      expect(p.spentMinor, 6000);
      expect(p.remainingMinor, 94000);
    });

    test('accepts a per-category spend map for scoped budgets', () {
      final p = _calc(
        period: _oct2026(),
        today: DateTime(2026, 10, 15),
        scope: BudgetScope.group,
        spentByCategoryMinor: const {'food': 30000, 'transport': 15000},
        allocatedByCategoryMinor: const {'food': 50000, 'transport': 20000},
      );
      expect(p.spentMinor, 45000);
      expect(p.remainingMinor, 55000);
    });

    test('rejects missing or ambiguous spend sources', () {
      expect(
        () => _calc(period: _oct2026(), today: DateTime(2026, 10, 15)),
        throwsArgumentError,
      );
      expect(
        () => _calc(
          period: _oct2026(),
          today: DateTime(2026, 10, 15),
          totalSpentMinor: 1000,
          dailySpendMinor: List<int>.filled(31, 0),
        ),
        throwsArgumentError,
      );
    });

    test('rejects a per-day list with the wrong length', () {
      expect(
        () => _calc(
          period: _oct2026(),
          today: DateTime(2026, 10, 15),
          dailySpendMinor: List<int>.filled(30, 0),
        ),
        throwsArgumentError,
      );
    });

    test('rejects negative amounts', () {
      expect(
        () => _calc(
          amountMinor: -1,
          period: _oct2026(),
          today: DateTime(2026, 10, 15),
          totalSpentMinor: 0,
        ),
        throwsArgumentError,
      );
      expect(
        () => _calc(
          period: _oct2026(),
          today: DateTime(2026, 10, 15),
          totalSpentMinor: -5,
        ),
        throwsArgumentError,
      );
      expect(
        () => _calc(
          period: _oct2026(),
          today: DateTime(2026, 10, 15),
          dailySpendMinor: List<int>.filled(31, 0)..[7] = -1,
        ),
        throwsArgumentError,
      );
    });

    test('scoped budgets require the per-category spend map', () {
      expect(
        () => _calc(
          period: _oct2026(),
          today: DateTime(2026, 10, 15),
          scope: BudgetScope.group,
          totalSpentMinor: 1000,
        ),
        throwsArgumentError,
      );
    });

    test('overall budgets reject per-category maps', () {
      expect(
        () => _calc(
          period: _oct2026(),
          today: DateTime(2026, 10, 15),
          spentByCategoryMinor: const {'food': 1000},
        ),
        throwsArgumentError,
      );
    });
  });

  group('period boundaries', () {
    test('spend on start/end counts; day before/after is excluded', () {
      final period = _oct2026();
      // (date, amount) expense transactions; the data layer only passes
      // in-period spend, so out-of-range rows never reach the calculator.
      final txs = [
        (DateTime(2026, 9, 30), 5000), // day before: excluded
        (DateTime(2026, 10), 1000), // start: included
        (DateTime(2026, 10, 15), 2000),
        (DateTime(2026, 10, 31), 3000), // end: included
        (DateTime(2026, 11), 4000), // day after: excluded
      ];
      final daily = List<int>.filled(period.dayCount, 0);
      for (final (date, amount) in txs) {
        if (period.contains(date)) {
          daily[_dayIndex(period, date)] += amount;
        }
      }
      final p = _calc(
        period: period,
        today: DateTime(2026, 10, 31),
        dailySpendMinor: daily,
      );
      expect(p.spentMinor, 6000);
    });
  });

  group('core math', () {
    test('mid-period progress fields', () {
      final p = _calc(
        period: _oct2026(),
        today: DateTime(2026, 10, 16),
        totalSpentMinor: 40000,
      );
      expect(p.daysTotal, 31);
      expect(p.daysElapsed, 16);
      expect(p.daysRemaining, 15);
      expect(p.effectiveBudgetMinor, 100000);
      expect(p.remainingMinor, 60000);
      expect(p.percentUsedBasisPoints, 4000); // 40.00%
      // expected = 100000 * 16 / 31 = 51612.90... -> 51613
      expect(p.expectedSpendByNowMinor, 51613);
      // projected = 40000 * 31 / 16 = 77500 exactly
      expect(p.projectedTotalMinor, 77500);
      expect(p.overBudget, isFalse);
      // spent 40000 < expected 51613 -> ahead of pace
      expect(p.pacing, BudgetPacing.ahead);
      expect(p.carryOutMinor, 60000);
      expect(p.periodStart, DateTime(2026, 10));
      expect(p.periodEnd, DateTime(2026, 10, 31));
    });

    test('percent rounds half-up', () {
      final up = _calc(
        amountMinor: 300,
        period: _oct2026(),
        today: DateTime(2026, 10, 31),
        totalSpentMinor: 200, // 66.666...% -> 6667
      );
      expect(up.percentUsedBasisPoints, 6667);
      final down = _calc(
        amountMinor: 300,
        period: _oct2026(),
        today: DateTime(2026, 10, 31),
        totalSpentMinor: 100, // 33.333...% -> 3333
      );
      expect(down.percentUsedBasisPoints, 3333);
    });

    test('expected spend rounds half-up', () {
      final p = _calc(
        period: DatePeriod(
          start: DateTime(2026, 10),
          end: DateTime(2026, 10, 6),
        ), // 6 days
        today: DateTime(2026, 10), // elapsed 1
        totalSpentMinor: 0,
      );
      // 100000 * 1 / 6 = 16666.666... -> 16667
      expect(p.expectedSpendByNowMinor, 16667);
    });

    test('projection rounds half-up', () {
      final p = _calc(
        period: DatePeriod(
          start: DateTime(2026, 10),
          end: DateTime(2026, 10, 7),
        ), // 7 days
        today: DateTime(2026, 10, 3), // elapsed 3
        totalSpentMinor: 20000,
      );
      // 20000 * 7 / 3 = 46666.666... -> 46667
      expect(p.projectedTotalMinor, 46667);
    });

    test('no elapsed days: projection and expectation are 0', () {
      final p = _calc(
        period: _oct2026(),
        today: DateTime(2026, 9, 15), // before the period starts
        totalSpentMinor: 0,
      );
      expect(p.daysElapsed, 0);
      expect(p.daysRemaining, 31);
      expect(p.expectedSpendByNowMinor, 0);
      expect(p.projectedTotalMinor, 0);
      expect(p.pacing, BudgetPacing.onTrack);
    });

    test('today past the period end clamps elapsed to the full period', () {
      final p = _calc(
        period: _oct2026(),
        today: DateTime(2026, 12, 25),
        totalSpentMinor: 90000,
      );
      expect(p.daysElapsed, 31);
      expect(p.daysRemaining, 0);
      expect(p.expectedSpendByNowMinor, 100000);
      expect(p.projectedTotalMinor, 90000);
      expect(p.pacing, BudgetPacing.ahead);
    });

    test('zero effective budget', () {
      final none = _calc(
        period: _oct2026(),
        today: DateTime(2026, 10, 31),
        carryInMinor: -100000, // prior overspend wipes the budget out
        totalSpentMinor: 0,
      );
      expect(none.effectiveBudgetMinor, 0);
      expect(none.percentUsedBasisPoints, 0);
      expect(none.overBudget, isFalse);

      final some = _calc(
        period: _oct2026(),
        today: DateTime(2026, 10, 31),
        carryInMinor: -100000,
        totalSpentMinor: 5000,
      );
      // Any spend against no budget reads as fully used.
      expect(some.percentUsedBasisPoints, 10000);
      expect(some.overBudget, isTrue);
      expect(some.pacing, BudgetPacing.over);
      expect(some.remainingMinor, -5000);
    });

    test('negative carry shrinks the effective budget', () {
      final p = _calc(
        period: _oct2026(),
        today: DateTime(2026, 10, 31),
        carryInMinor: -30000,
        totalSpentMinor: 70000,
      );
      expect(p.effectiveBudgetMinor, 70000);
      expect(p.remainingMinor, 0);
      expect(p.percentUsedBasisPoints, 10000);
      expect(p.overBudget, isFalse);
      expect(p.pacing, BudgetPacing.onTrack);
    });

    test('pacing transitions', () {
      // 30000 over 31 days, today Oct 10 -> elapsed 10,
      // expected = 30000 * 10 / 31 = 9677.41... -> 9677
      BudgetPacing pacingFor(int spent) => _calc(
        amountMinor: 30000,
        period: _oct2026(),
        today: DateTime(2026, 10, 10),
        totalSpentMinor: spent,
      ).pacing;

      expect(pacingFor(9677), BudgetPacing.onTrack);
      expect(pacingFor(5000), BudgetPacing.ahead);
      expect(pacingFor(20000), BudgetPacing.behind);
      expect(pacingFor(30001), BudgetPacing.over);
    });
  });

  group('overspend', () {
    test('150% used: negative remaining, exact percent', () {
      final p = _calc(
        period: _oct2026(),
        today: DateTime(2026, 10, 31),
        totalSpentMinor: 150000,
      );
      expect(p.spentMinor, 150000);
      expect(p.remainingMinor, -50000);
      expect(p.percentUsedBasisPoints, 15000);
      expect(p.overBudget, isTrue);
      expect(p.pacing, BudgetPacing.over);
      expect(
        BudgetProgressCalculator.carryOutMinor(
          effectiveBudgetMinor: p.effectiveBudgetMinor,
          spentMinor: p.spentMinor,
        ),
        -50000,
      );
    });
  });

  group('rollover', () {
    test('carry-out of period N becomes carry-in of N+1, incl. overspend', () {
      DatePeriod month(int m) => monthlyPeriod(DateTime(2026, m, 15));

      // Period 1: overspend -> negative carry.
      final p1 = _calc(
        period: month(10),
        today: DateTime(2026, 10, 31),
        totalSpentMinor: 120000,
      );
      expect(p1.remainingMinor, -20000);
      expect(p1.percentUsedBasisPoints, 12000);
      expect(p1.pacing, BudgetPacing.over);
      final carry1 = p1.carryOutMinor;
      expect(carry1, -20000);

      // Period 2: negative carry shrinks the effective budget.
      final p2 = _calc(
        period: month(11),
        today: DateTime(2026, 11, 30),
        carryInMinor: carry1,
        totalSpentMinor: 50000,
      );
      expect(p2.effectiveBudgetMinor, 80000);
      expect(p2.remainingMinor, 30000);
      // 50000 / 80000 = 62.50% -> 6250
      expect(p2.percentUsedBasisPoints, 6250);
      expect(p2.overBudget, isFalse);
      expect(p2.pacing, BudgetPacing.ahead);
      final carry2 = p2.carryOutMinor;
      expect(carry2, 30000);

      // Period 3: positive carry grows the effective budget.
      final p3 = _calc(
        period: month(12),
        today: DateTime(2026, 12, 31),
        carryInMinor: carry2,
        totalSpentMinor: 130000,
      );
      expect(p3.effectiveBudgetMinor, 130000);
      expect(p3.remainingMinor, 0);
      expect(p3.percentUsedBasisPoints, 10000);
      expect(p3.overBudget, isFalse);
      expect(p3.pacing, BudgetPacing.onTrack);
      expect(p3.carryOutMinor, 0);
    });

    test('12-month rollover simulation', () {
      // Phase 2 acceptance criterion: 12 consecutive months, deterministic
      // spend, exact carry-chain math.
      const amount = 100000;
      var period = monthlyPeriod(DateTime(2026, 1, 15));
      var carryIn = 0;
      for (var m = 0; m < 12; m++) {
        final spend = 60000 + m * 5000; // 60000 .. 115000
        final progress = _calc(
          period: period,
          today: period.end,
          carryInMinor: carryIn,
          totalSpentMinor: spend,
        );
        // Independent brute-force chain: carry accumulates amount - spend.
        final expectedCarry = carryIn + amount - spend;
        expect(progress.effectiveBudgetMinor, amount + carryIn);
        expect(progress.remainingMinor, expectedCarry);
        expect(
          BudgetProgressCalculator.carryOutMinor(
            effectiveBudgetMinor: progress.effectiveBudgetMinor,
            spentMinor: progress.spentMinor,
          ),
          expectedCarry,
        );
        carryIn = expectedCarry;
        period = nextMonthlyPeriod(period);
      }
      // Σ spend = 12*60000 + 5000*(0+...+11) = 720000 + 330000 = 1050000,
      // so the final carry is exactly 1200000 - 1050000.
      expect(carryIn, 150000);
    });
  });

  group('period types', () {
    test('weekly anchored window with mid-week pacing', () {
      // 2026-10-01 is a Thursday; anchored weeks start on the anchor date.
      final period = budgetPeriod(
        BudgetPeriodInput(
          periodType: BudgetPeriodType.weekly,
          anchorStartDate: DateTime(2026, 10),
        ),
      );
      expect(period.start, DateTime(2026, 10));
      expect(period.end, DateTime(2026, 10, 7));

      final daily = [5000, 8000, 0, 12000, 0, 0, 0];
      final p = _calc(
        amountMinor: 70000,
        period: period,
        today: DateTime(2026, 10, 4), // 4 days elapsed
        dailySpendMinor: daily,
      );
      expect(p.daysTotal, 7);
      expect(p.daysElapsed, 4);
      expect(p.daysRemaining, 3);
      expect(p.spentMinor, 25000);
      expect(p.remainingMinor, 45000);
      // 25000 / 70000 = 35.714...% -> 3571
      expect(p.percentUsedBasisPoints, 3571);
      // expected = 70000 * 4 / 7 = 40000 exactly -> ahead
      expect(p.expectedSpendByNowMinor, 40000);
      expect(p.pacing, BudgetPacing.ahead);
      // projected = 25000 * 7 / 4 = 43750 exactly
      expect(p.projectedTotalMinor, 43750);
    });

    test('month-start-day 15: Sep 15 - Oct 14 window', () {
      final period = monthlyPeriod(DateTime(2026, 9, 20), monthStartDay: 15);
      expect(period.start, DateTime(2026, 9, 15));
      expect(period.end, DateTime(2026, 10, 14));

      final p = _calc(
        period: period,
        today: DateTime(2026, 10), // 17 days elapsed (Sep 15..Oct 1)
        totalSpentMinor: 70000,
      );
      expect(p.daysTotal, 30);
      expect(p.daysElapsed, 17);
      expect(p.daysRemaining, 13);
      // expected = 100000 * 17 / 30 = 56666.66... -> 56667 -> behind
      expect(p.expectedSpendByNowMinor, 56667);
      expect(p.pacing, BudgetPacing.behind);
      // projected = 70000 * 30 / 17 = 123529.41... -> 123529
      expect(p.projectedTotalMinor, 123529);
    });

    test('custom 10-day range', () {
      final period = customPeriod(DateTime(2026, 3, 5), DateTime(2026, 3, 14));
      expect(period.dayCount, 10);
      final p = _calc(
        amountMinor: 10000,
        period: period,
        today: DateTime(2026, 3, 9), // 5 days elapsed
        totalSpentMinor: 3000,
      );
      expect(p.daysTotal, 10);
      expect(p.daysElapsed, 5);
      expect(p.daysRemaining, 5);
      // expected = 10000 * 5 / 10 = 5000 -> ahead
      expect(p.expectedSpendByNowMinor, 5000);
      expect(p.pacing, BudgetPacing.ahead);
      // projected = 3000 * 10 / 5 = 6000
      expect(p.projectedTotalMinor, 6000);
      expect(p.percentUsedBasisPoints, 3000);
    });

    test('leap year: Feb 29 spend counts in a 29-day period', () {
      final period = monthlyPeriod(DateTime(2024, 2, 29));
      expect(period.start, DateTime(2024, 2));
      expect(period.end, DateTime(2024, 2, 29));
      expect(period.dayCount, 29);

      final daily = List<int>.filled(29, 0)..[28] = 2900; // Feb 29
      final p = _calc(
        period: period,
        today: DateTime(2024, 2, 29),
        dailySpendMinor: daily,
      );
      expect(p.spentMinor, 2900);
      expect(p.daysElapsed, 29);
      expect(p.daysRemaining, 0);
    });

    test('Feb 28/29 boundaries: non-leap February has 28 days', () {
      final period = monthlyPeriod(DateTime(2023, 2, 15));
      expect(period.start, DateTime(2023, 2));
      expect(period.end, DateTime(2023, 2, 28));
      expect(period.dayCount, 28);

      final daily = List<int>.filled(28, 100)..[27] = 500; // Feb 28
      final p = _calc(
        period: period,
        today: DateTime(2023, 2, 28),
        dailySpendMinor: daily,
      );
      expect(p.spentMinor, 27 * 100 + 500);
    });
  });

  group('scoped budgets', () {
    test('group scope aggregates per-category maps', () {
      final p = _calc(
        period: _oct2026(),
        today: DateTime(2026, 10, 16),
        scope: BudgetScope.group,
        spentByCategoryMinor: const {'food': 30000, 'transport': 15000},
        allocatedByCategoryMinor: const {
          'food': 50000,
          'transport': 20000,
          'fun': 10000,
        },
      );
      expect(p.spentMinor, 45000);
      expect(p.effectiveBudgetMinor, 100000);
      expect(p.remainingMinor, 55000);

      final lines = p.categoryProgress;
      expect(lines.map((l) => l.categoryId), ['food', 'fun', 'transport']);

      final food = lines[0];
      expect(food.allocatedMinor, 50000);
      expect(food.spentMinor, 30000);
      expect(food.remainingMinor, 20000);
      expect(food.percentUsedBasisPoints, 6000);
      expect(food.overBudget, isFalse);

      final fun = lines[1];
      expect(fun.allocatedMinor, 10000);
      expect(fun.spentMinor, 0);
      expect(fun.remainingMinor, 10000);
      expect(fun.percentUsedBasisPoints, 0);
      expect(fun.overBudget, isFalse);

      final transport = lines[2];
      expect(transport.allocatedMinor, 20000);
      expect(transport.spentMinor, 15000);
      expect(transport.remainingMinor, 5000);
      expect(transport.percentUsedBasisPoints, 7500);
      expect(transport.overBudget, isFalse);
    });

    test('category scope with a single category', () {
      final p = _calc(
        amountMinor: 50000,
        period: _oct2026(),
        today: DateTime(2026, 10, 31),
        scope: BudgetScope.category,
        spentByCategoryMinor: const {'food': 60000},
        allocatedByCategoryMinor: const {'food': 50000},
      );
      expect(p.spentMinor, 60000);
      expect(p.remainingMinor, -10000);
      expect(p.overBudget, isTrue);
      expect(p.pacing, BudgetPacing.over);

      final line = p.categoryProgress.single;
      expect(line.categoryId, 'food');
      expect(line.spentMinor, 60000);
      expect(line.allocatedMinor, 50000);
      expect(line.remainingMinor, -10000);
      expect(line.percentUsedBasisPoints, 12000);
      expect(line.overBudget, isTrue);
    });

    test('category with spend but no allocation reads as fully used', () {
      final p = _calc(
        period: _oct2026(),
        today: DateTime(2026, 10, 31),
        scope: BudgetScope.group,
        spentByCategoryMinor: const {'food': 1000},
      );
      final line = p.categoryProgress.single;
      expect(line.allocatedMinor, 0);
      expect(line.percentUsedBasisPoints, 10000);
      expect(line.overBudget, isTrue);
    });

    test('overall scope has no category lines', () {
      final p = _calc(
        period: _oct2026(),
        today: DateTime(2026, 10, 15),
        totalSpentMinor: 1000,
      );
      expect(p.categoryProgress, isEmpty);
    });
  });

  group('fuzz', () {
    test('10k transactions match an independent brute-force recomputation', () {
      final random = Random(20261001);
      const categoryIds = ['cat-0', 'cat-1', 'cat-2', 'cat-3', 'cat-4'];
      final windowStart = DateTime(2026, 7); // 92-day window
      const windowDays = 92;
      final period = DatePeriod(
        start: DateTime(2026, 8),
        end: DateTime(2026, 8, 31),
      );

      // Brute-force accumulators, written as a plain loop independent of
      // the calculator: only expenses inside the period count.
      final bruteDaily = List<int>.filled(period.dayCount, 0);
      final bruteByCategory = <String, int>{};
      var bruteSpent = 0;
      for (var i = 0; i < 10000; i++) {
        final dayOffset = random.nextInt(windowDays);
        final date = DateTime(
          windowStart.year,
          windowStart.month,
          windowStart.day + dayOffset,
        );
        final kind = random.nextInt(100);
        final isExpense = kind < 85; // 10% income, 5% transfers: not spend
        final categoryId = categoryIds[random.nextInt(categoryIds.length)];
        final amount = 1 + random.nextInt(5000);
        if (isExpense && period.contains(date)) {
          bruteDaily[_dayIndex(period, date)] += amount;
          bruteByCategory[categoryId] =
              (bruteByCategory[categoryId] ?? 0) + amount;
          bruteSpent += amount;
        }
      }

      const amount = 2500000;
      const carryIn = 123456;
      const effective = amount + carryIn;
      final today = DateTime(2026, 8, 20);

      // Overall scope from the per-day list.
      final overall = _calc(
        amountMinor: amount,
        period: period,
        today: today,
        carryInMinor: carryIn,
        dailySpendMinor: bruteDaily,
      );
      expect(overall.spentMinor, bruteSpent);
      expect(overall.effectiveBudgetMinor, effective);
      expect(overall.remainingMinor, effective - bruteSpent);
      // Independent percent recomputation (documented formula, written out
      // here rather than calling the calculator's internals).
      final expectedBps =
          ((BigInt.from(bruteSpent) * BigInt.from(20000) +
                      BigInt.from(effective)) ~/
                  (BigInt.from(effective) * BigInt.from(2)))
              .toInt();
      expect(overall.percentUsedBasisPoints, expectedBps);
      expect(overall.daysElapsed, 20);
      expect(overall.daysTotal, 31);
      expect(overall.daysRemaining, 11);

      // Group scope from the per-category map aggregates to the same total.
      final grouped = _calc(
        amountMinor: amount,
        period: period,
        today: today,
        carryInMinor: carryIn,
        scope: BudgetScope.group,
        spentByCategoryMinor: bruteByCategory,
        allocatedByCategoryMinor: const {
          'cat-0': 600000,
          'cat-1': 600000,
          'cat-2': 600000,
          'cat-3': 600000,
          'cat-4': 600000,
        },
      );
      expect(grouped.spentMinor, bruteSpent);
      expect(grouped.remainingMinor, effective - bruteSpent);
      expect(grouped.percentUsedBasisPoints, expectedBps);
      expect(
        grouped.categoryProgress.fold<int>(
          0,
          (sum, line) => sum + line.spentMinor,
        ),
        bruteSpent,
      );
      for (final line in grouped.categoryProgress) {
        expect(line.spentMinor, bruteByCategory[line.categoryId]);
      }
    });
  });
}
