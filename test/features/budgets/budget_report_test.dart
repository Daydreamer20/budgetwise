import 'package:budgetwise/core/database/tables/budgets.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/budgets/domain/budget_report.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final period = DatePeriod(
    start: DateTime(2026, 10),
    end: DateTime(2026, 10, 31),
  );

  CategoryDisplay cat(String name, {String? parentId}) =>
      (name: name, parentId: parentId);

  group('buildBudgetReport scoped', () {
    test('rows cover every allocated category, variance signs, sorted', () {
      final report = buildBudgetReport(
        period: period,
        scope: BudgetScope.group,
        allocatedMinorByCategoryId: {'b': 20000, 'a': 10000},
        categoriesById: {'a': cat('Groceries'), 'b': cat('Dining')},
        spentMinorByCategoryId: {'a': 12000, 'b': 5000},
      );
      // Sorted by name: Dining first.
      expect(report.rows.map((r) => r.categoryId), ['b', 'a']);

      final dining = report.rows[0];
      expect(dining.budgetedMinor, 20000);
      expect(dining.actualMinor, 5000);
      expect(dining.varianceMinor, 15000); // under budget: positive
      expect(dining.percentUsedBasisPoints, 2500);

      final groceries = report.rows[1];
      expect(groceries.varianceMinor, -2000); // over: negative
      expect(groceries.percentUsedBasisPoints, 12000);

      expect(report.totalBudgetedMinor, 30000);
      expect(report.totalActualMinor, 17000);
      expect(report.totalVarianceMinor, 13000);
      expect(report.totalPercentUsedBasisPoints, 5667); // 17/30 half-up
    });

    test('zero-spend categories show 0 actual, full variance, 0%', () {
      final report = buildBudgetReport(
        period: period,
        scope: BudgetScope.category,
        allocatedMinorByCategoryId: {'a': 10000},
        categoriesById: {'a': cat('Groceries')},
        spentMinorByCategoryId: const {},
      );
      final row = report.rows.single;
      expect(row.actualMinor, 0);
      expect(row.varianceMinor, 10000);
      expect(row.percentUsedBasisPoints, 0);
    });

    test('spend on non-allocated categories is dropped', () {
      final report = buildBudgetReport(
        period: period,
        scope: BudgetScope.group,
        allocatedMinorByCategoryId: {'a': 10000},
        categoriesById: {'a': cat('Groceries'), 'x': cat('Other')},
        spentMinorByCategoryId: {'a': 1000, 'x': 99999},
      );
      expect(report.rows.map((r) => r.categoryId), ['a']);
      expect(report.totalActualMinor, 1000);
    });

    test('unknown category names fall back to the id', () {
      final report = buildBudgetReport(
        period: period,
        scope: BudgetScope.group,
        allocatedMinorByCategoryId: {'missing': 10000},
        categoriesById: const {},
        spentMinorByCategoryId: const {},
      );
      expect(report.rows.single.categoryName, 'missing');
    });

    test('exact spend gives zero variance and 10000 bps', () {
      final report = buildBudgetReport(
        period: period,
        scope: BudgetScope.group,
        allocatedMinorByCategoryId: {'a': 7500},
        categoriesById: {'a': cat('Groceries')},
        spentMinorByCategoryId: {'a': 7500},
      );
      final row = report.rows.single;
      expect(row.varianceMinor, 0);
      expect(row.percentUsedBasisPoints, 10000);
    });

    test('percent rounds half-up: 1/3 -> 3333, 2/3 -> 6667', () {
      final report = buildBudgetReport(
        period: period,
        scope: BudgetScope.group,
        allocatedMinorByCategoryId: {'a': 300, 'b': 300},
        categoriesById: {'a': cat('A'), 'b': cat('B')},
        spentMinorByCategoryId: {'a': 100, 'b': 200},
      );
      expect(report.rows[0].percentUsedBasisPoints, 3333);
      expect(report.rows[1].percentUsedBasisPoints, 6667);
    });

    test('rejects negative allocation or spend', () {
      expect(
        () => buildBudgetReport(
          period: period,
          scope: BudgetScope.group,
          allocatedMinorByCategoryId: {'a': -1},
          categoriesById: {'a': cat('A')},
          spentMinorByCategoryId: const {},
        ),
        throwsArgumentError,
      );
      expect(
        () => buildBudgetReport(
          period: period,
          scope: BudgetScope.group,
          allocatedMinorByCategoryId: {'a': 100},
          categoriesById: {'a': cat('A')},
          spentMinorByCategoryId: {'a': -1},
        ),
        throwsArgumentError,
      );
    });
  });

  group('buildBudgetReport overall', () {
    test('child spend rolls up to the top-level parent', () {
      final report = buildBudgetReport(
        period: period,
        scope: BudgetScope.overall,
        allocatedMinorByCategoryId: const {},
        categoriesById: {
          'food': cat('Food'),
          'groceries': cat('Groceries', parentId: 'food'),
          'dining': cat('Dining', parentId: 'food'),
          'transport': cat('Transport'),
        },
        spentMinorByCategoryId: {
          'groceries': 12000,
          'dining': 3000,
          'transport': 5000,
        },
      );
      expect(report.rows.map((r) => r.categoryId), ['food', 'transport']);
      final food = report.rows[0];
      expect(food.categoryName, 'Food');
      expect(food.budgetedMinor, 0);
      expect(food.actualMinor, 15000);
      expect(food.varianceMinor, -15000);
      // No budget line: any spend reads as fully used.
      expect(food.percentUsedBasisPoints, 10000);

      expect(report.totalBudgetedMinor, 0);
      expect(report.totalActualMinor, 20000);
      expect(report.totalVarianceMinor, -20000);
      expect(report.totalPercentUsedBasisPoints, 10000);
    });

    test('zero-spend categories produce no rows', () {
      final report = buildBudgetReport(
        period: period,
        scope: BudgetScope.overall,
        allocatedMinorByCategoryId: const {},
        categoriesById: {'a': cat('A')},
        spentMinorByCategoryId: {'a': 0},
      );
      expect(report.rows, isEmpty);
      expect(report.totalActualMinor, 0);
      expect(report.totalPercentUsedBasisPoints, 0);
    });

    test('unknown categories count as their own top level', () {
      final report = buildBudgetReport(
        period: period,
        scope: BudgetScope.overall,
        allocatedMinorByCategoryId: const {},
        categoriesById: const {},
        spentMinorByCategoryId: {'mystery': 1000},
      );
      final row = report.rows.single;
      expect(row.categoryId, 'mystery');
      expect(row.categoryName, 'mystery');
      expect(row.actualMinor, 1000);
    });

    test('empty spend map gives an empty report', () {
      final report = buildBudgetReport(
        period: period,
        scope: BudgetScope.overall,
        allocatedMinorByCategoryId: const {},
        categoriesById: const {},
        spentMinorByCategoryId: const {},
      );
      expect(report.rows, isEmpty);
      expect(report.totalBudgetedMinor, 0);
      expect(report.totalActualMinor, 0);
      expect(report.totalVarianceMinor, 0);
      expect(report.totalPercentUsedBasisPoints, 0);
    });
  });
}
