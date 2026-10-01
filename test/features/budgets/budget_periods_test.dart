import 'package:budgetwise/core/database/tables/budgets.dart';
import 'package:budgetwise/features/budgets/domain/budget_periods.dart';
import 'package:flutter_test/flutter_test.dart';

BudgetPeriodInput _input({
  required BudgetPeriodType periodType,
  required DateTime anchor,
  DateTime? customEnd,
  int monthStartDay = 1,
}) {
  return BudgetPeriodInput(
    periodType: periodType,
    anchorStartDate: anchor,
    customEndDate: customEnd,
    monthStartDay: monthStartDay,
  );
}

void main() {
  group('budgetPeriod', () {
    test('monthly: month containing the anchor', () {
      final period = budgetPeriod(
        _input(
          periodType: BudgetPeriodType.monthly,
          anchor: DateTime(2026, 10, 15),
        ),
      );
      expect(period.start, DateTime(2026, 10));
      expect(period.end, DateTime(2026, 10, 31));
    });

    test('monthly: honors month-start day', () {
      final period = budgetPeriod(
        _input(
          periodType: BudgetPeriodType.monthly,
          anchor: DateTime(2026, 10),
          monthStartDay: 15,
        ),
      );
      expect(period.start, DateTime(2026, 9, 15));
      expect(period.end, DateTime(2026, 10, 14));
    });

    test('monthly: leap-year February', () {
      final period = budgetPeriod(
        _input(
          periodType: BudgetPeriodType.monthly,
          anchor: DateTime(2024, 2, 29),
        ),
      );
      expect(period.start, DateTime(2024, 2));
      expect(period.end, DateTime(2024, 2, 29));
    });

    test('weekly: anchored 7-day window from the anchor date', () {
      // 2026-10-01 is a Thursday; weeks are anchored, not Monday-snapped.
      final period = budgetPeriod(
        _input(periodType: BudgetPeriodType.weekly, anchor: DateTime(2026, 10)),
      );
      expect(period.start, DateTime(2026, 10));
      expect(period.end, DateTime(2026, 10, 7));
    });

    test('custom: explicit range', () {
      final period = budgetPeriod(
        _input(
          periodType: BudgetPeriodType.custom,
          anchor: DateTime(2026, 10, 1, 15, 30),
          customEnd: DateTime(2026, 10, 10),
        ),
      );
      expect(period.start, DateTime(2026, 10));
      expect(period.end, DateTime(2026, 10, 10));
    });

    test('custom without an end date throws', () {
      expect(
        () => budgetPeriod(
          _input(periodType: BudgetPeriodType.custom, anchor: DateTime(2026)),
        ),
        throwsArgumentError,
      );
    });

    test('month-start day outside 1..31 throws', () {
      expect(
        () => budgetPeriod(
          _input(
            periodType: BudgetPeriodType.monthly,
            anchor: DateTime(2026),
            monthStartDay: 32,
          ),
        ),
        throwsRangeError,
      );
    });
  });

  group('nextBudgetPeriod', () {
    test('monthly: next calendar month', () {
      final next = nextBudgetPeriod(
        _input(
          periodType: BudgetPeriodType.monthly,
          anchor: DateTime(2026, 10, 15),
        ),
      );
      expect(next.start, DateTime(2026, 11));
      expect(next.end, DateTime(2026, 11, 30));
    });

    test('monthly: honors month-start day across the boundary', () {
      final next = nextBudgetPeriod(
        _input(
          periodType: BudgetPeriodType.monthly,
          anchor: DateTime(2026, 10),
          monthStartDay: 15,
        ),
      );
      expect(next.start, DateTime(2026, 10, 15));
      expect(next.end, DateTime(2026, 11, 14));
    });

    test('monthly: leap-year February advances to March', () {
      final next = nextBudgetPeriod(
        _input(
          periodType: BudgetPeriodType.monthly,
          anchor: DateTime(2024, 2, 29),
        ),
      );
      expect(next.start, DateTime(2024, 3));
      expect(next.end, DateTime(2024, 3, 31));
    });

    test('weekly: advances 7 days', () {
      final next = nextBudgetPeriod(
        _input(periodType: BudgetPeriodType.weekly, anchor: DateTime(2026, 10)),
      );
      expect(next.start, DateTime(2026, 10, 8));
      expect(next.end, DateTime(2026, 10, 14));
    });

    test('custom: shifts the same day count past the current end', () {
      final next = nextBudgetPeriod(
        _input(
          periodType: BudgetPeriodType.custom,
          anchor: DateTime(2026, 10),
          customEnd: DateTime(2026, 10, 10),
        ),
      );
      expect(next.start, DateTime(2026, 10, 11));
      expect(next.end, DateTime(2026, 10, 20));
    });

    test('custom: single-day range copies as a single day', () {
      final next = nextBudgetPeriod(
        _input(
          periodType: BudgetPeriodType.custom,
          anchor: DateTime(2026, 10),
          customEnd: DateTime(2026, 10),
        ),
      );
      expect(next.start, DateTime(2026, 10, 2));
      expect(next.end, DateTime(2026, 10, 2));
    });
  });
}
