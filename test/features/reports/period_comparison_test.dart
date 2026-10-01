import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/reports/domain/period_comparison.dart';
import 'package:budgetwise/features/reports/domain/report_periods.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('percentChangeBasisPoints', () {
    test('basic increases and decreases', () {
      expect(percentChangeBasisPoints(150, 100), 5000);
      expect(percentChangeBasisPoints(100, 150), -3333);
      expect(percentChangeBasisPoints(100, 100), 0);
    });

    test('zero previous period never divides by zero', () {
      // Both zero: no change.
      expect(percentChangeBasisPoints(0, 0), 0);
      // Undefined: there is no finite percentage change from nothing.
      expect(percentChangeBasisPoints(100, 0), isNull);
      expect(percentChangeBasisPoints(1, 0), isNull);
      // Spending dropping to zero is a full −100%.
      expect(percentChangeBasisPoints(0, 100), -10000);
    });

    test('rounding is half away from zero', () {
      // (2 − 4) / 4 = −50% exactly.
      expect(percentChangeBasisPoints(2, 4), -5000);
      expect(percentChangeBasisPoints(6, 4), 5000);
      // (4 − 3) / 3 = +33.33…% → 3333 bps.
      expect(percentChangeBasisPoints(4, 3), 3333);
      // (2 − 3) / 3 = −33.33…% → −3333 bps.
      expect(percentChangeBasisPoints(2, 3), -3333);
    });

    test('uses the magnitude of a negative previous value', () {
      // Net going from −100 to +50 against |−100|.
      expect(percentChangeBasisPoints(50, -100), 15000);
      expect(percentChangeBasisPoints(-50, -100), 5000);
    });
  });

  group('buildPeriodComparison', () {
    final current = DatePeriod(
      start: DateTime(2026, 9),
      end: DateTime(2026, 9, 30),
    );
    final previous = DatePeriod(
      start: DateTime(2026, 8),
      end: DateTime(2026, 8, 31),
    );

    TypeTotal type(TransactionType t, String currency, int total) =>
        TypeTotal(type: t, currencyCode: currency, totalMinor: total, count: 1);

    CategoryTotal category(
      String? id,
      String? name,
      String currency,
      int total,
    ) => CategoryTotal(
      categoryId: id,
      categoryName: name,
      currencyCode: currency,
      totalMinor: total,
      count: 1,
    );

    PeriodComparisonView build({
      required List<TypeTotal> currentByType,
      required List<TypeTotal> previousByType,
      required List<CategoryTotal> currentByCategory,
      required List<CategoryTotal> previousByCategory,
      ReportComparisonMode mode = ReportComparisonMode.monthOverMonth,
    }) => buildPeriodComparison(
      currencyCode: 'PHP',
      currentPeriod: current,
      comparisonPeriod: previous,
      mode: mode,
      currentByType: currentByType,
      previousByType: previousByType,
      currentByCategory: currentByCategory,
      previousByCategory: previousByCategory,
    );

    test('income, expense, and net with deltas and percents', () {
      final view = build(
        currentByType: [
          type(TransactionType.income, 'PHP', 50000),
          type(TransactionType.expense, 'PHP', 10000),
        ],
        previousByType: [
          type(TransactionType.income, 'PHP', 30000),
          type(TransactionType.expense, 'PHP', 6000),
        ],
        currentByCategory: [category('food', 'Food', 'PHP', 10000)],
        previousByCategory: [category('food', 'Food', 'PHP', 6000)],
      );

      expect(view.income.currentMinor, 50000);
      expect(view.income.previousMinor, 30000);
      expect(view.income.deltaMinor, 20000);
      expect(view.income.changeBasisPoints, 6667);

      expect(view.expense.currentMinor, 10000);
      expect(view.expense.previousMinor, 6000);
      expect(view.expense.deltaMinor, 4000);
      expect(view.expense.changeBasisPoints, 6667);

      expect(view.net.currentMinor, 40000);
      expect(view.net.previousMinor, 24000);
      expect(view.net.deltaMinor, 16000);
      expect(view.net.changeBasisPoints, 6667);

      expect(view.categories, hasLength(1));
      expect(view.categories.single.categoryName, 'Food');
      expect(view.categories.single.changeBasisPoints, 6667);
    });

    test('empty previous period: changes are undefined, not infinite', () {
      final view = build(
        currentByType: [
          type(TransactionType.income, 'PHP', 50000),
          type(TransactionType.expense, 'PHP', 10000),
        ],
        previousByType: const [],
        currentByCategory: [category('food', 'Food', 'PHP', 10000)],
        previousByCategory: const [],
      );

      expect(view.income.changeBasisPoints, isNull);
      expect(view.expense.changeBasisPoints, isNull);
      expect(view.net.changeBasisPoints, isNull);
      expect(view.categories.single.changeBasisPoints, isNull);
      // Deltas are still exact.
      expect(view.expense.deltaMinor, 10000);
      expect(view.isEmpty, isFalse);
    });

    test('both windows empty: zero change and isEmpty', () {
      final view = build(
        currentByType: const [],
        previousByType: const [],
        currentByCategory: const [],
        previousByCategory: const [],
      );
      expect(view.income.changeBasisPoints, 0);
      expect(view.net.deltaMinor, 0);
      expect(view.isEmpty, isTrue);
    });

    test('categories are the union of both windows, current first', () {
      final view = build(
        currentByType: [type(TransactionType.expense, 'PHP', 13000)],
        previousByType: [type(TransactionType.expense, 'PHP', 9000)],
        currentByCategory: [
          category('food', 'Food', 'PHP', 10000),
          category('new', 'New', 'PHP', 3000),
        ],
        previousByCategory: [
          category('food', 'Food', 'PHP', 4000),
          category('gone', 'Gone', 'PHP', 5000),
        ],
      );

      expect(view.categories.map((c) => c.categoryName), [
        'Food',
        'New',
        'Gone',
      ]);
      // "Gone" disappeared: −100%.
      expect(view.categories[2].changeBasisPoints, -10000);
      // "New" appeared: undefined.
      expect(view.categories[1].changeBasisPoints, isNull);
    });

    test('uncategorized rows aggregate under the null category id', () {
      final view = build(
        currentByType: [type(TransactionType.expense, 'PHP', 7000)],
        previousByType: [type(TransactionType.expense, 'PHP', 3000)],
        currentByCategory: [category(null, null, 'PHP', 7000)],
        previousByCategory: [category(null, null, 'PHP', 3000)],
      );
      expect(view.categories, hasLength(1));
      expect(view.categories.single.categoryId, isNull);
      expect(view.categories.single.changeBasisPoints, 13333);
    });

    test('other currencies are ignored', () {
      final view = build(
        currentByType: [
          type(TransactionType.income, 'PHP', 50000),
          type(TransactionType.income, 'USD', 99999),
        ],
        previousByType: const [],
        currentByCategory: [category('food', 'Food', 'USD', 99999)],
        previousByCategory: const [],
      );
      expect(view.income.currentMinor, 50000);
      expect(view.categories, isEmpty);
    });

    test('category rows are capped at the row limit', () {
      final view = build(
        currentByType: [type(TransactionType.expense, 'PHP', 80000)],
        previousByType: const [],
        currentByCategory: [
          for (var i = 0; i < 10; i++)
            category('c$i', 'Category $i', 'PHP', 8000 - i * 100),
        ],
        previousByCategory: const [],
      );
      expect(view.categories, hasLength(comparisonCategoryRowLimit));
      expect(view.categories.first.categoryName, 'Category 0');
    });

    test('mode is carried through to the view', () {
      final view = build(
        currentByType: const [],
        previousByType: const [],
        currentByCategory: const [],
        previousByCategory: const [],
        mode: ReportComparisonMode.yearOverYear,
      );
      expect(view.mode, ReportComparisonMode.yearOverYear);
      expect(view.currentPeriod, current);
      expect(view.comparisonPeriod, previous);
    });
  });
}
