import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/reports/domain/report_view_models.dart';
import 'package:flutter_test/flutter_test.dart';

CategoryTotal _category({
  required int totalMinor,
  String? id,
  String? name,
  String currency = 'PHP',
}) => CategoryTotal(
  categoryId: id,
  categoryName: name,
  currencyCode: currency,
  totalMinor: totalMinor,
  count: 1,
);

DayTotal _day(int day, {required int totalMinor, String currency = 'PHP'}) =>
    DayTotal(
      day: DateTime(2026, 9, day),
      currencyCode: currency,
      totalMinor: totalMinor,
      count: 1,
    );

DatePeriod _period(int year, int month) =>
    DatePeriod(start: DateTime(year, month), end: DateTime(year, month + 1));

void main() {
  group('buildDonutView', () {
    test('shares are proportional and sum to 10000 basis points', () {
      final view = buildDonutView([
        _category(name: 'Food', totalMinor: 6000),
        _category(name: 'Rent', totalMinor: 4000),
      ], currencyCode: 'PHP');
      expect(view.totalMinor, 10000);
      expect(view.slices, hasLength(2));
      expect(view.slices[0].shareBasisPoints, 6000);
      expect(view.slices[1].shareBasisPoints, 4000);
      expect(
        view.slices.fold<int>(0, (sum, s) => sum + s.shareBasisPoints),
        10000,
      );
    });

    test('rounding remainder goes to the largest slice', () {
      // 1/3 each -> 3333, 3333, 3333 leaves 1 bp; largest slice takes it.
      final view = buildDonutView([
        _category(name: 'A', totalMinor: 100),
        _category(name: 'B', totalMinor: 100),
        _category(name: 'C', totalMinor: 100),
      ], currencyCode: 'PHP');
      expect(view.slices[0].shareBasisPoints, 3334);
      expect(
        view.slices.fold<int>(0, (sum, s) => sum + s.shareBasisPoints),
        10000,
      );
    });

    test(
      'uncategorized rows keep a null category name for the UI to label',
      () {
        final view = buildDonutView([
          _category(totalMinor: 500),
        ], currencyCode: 'PHP');
        expect(view.slices.single.categoryName, isNull);
      },
    );

    test('other currencies are excluded', () {
      final view = buildDonutView([
        _category(name: 'Food', totalMinor: 6000),
        _category(name: 'Food', currency: 'USD', totalMinor: 99999),
      ], currencyCode: 'PHP');
      expect(view.totalMinor, 6000);
    });

    test('empty input produces an empty view with zero total', () {
      final view = buildDonutView(const [], currencyCode: 'PHP');
      expect(view.slices, isEmpty);
      expect(view.totalMinor, 0);
    });

    test('slices are sorted largest-first', () {
      final view = buildDonutView([
        _category(name: 'Small', totalMinor: 100),
        _category(name: 'Big', totalMinor: 900),
      ], currencyCode: 'PHP');
      expect(view.slices[0].categoryName, 'Big');
    });
  });

  group('buildIncomeExpenseBars', () {
    IncomeExpenseBarsView buildBars(
      List<DayTotal> expenses,
      List<DayTotal> incomes, [
      List<DatePeriod>? periods,
    ]) => buildIncomeExpenseBars(
      incomeByDay: incomes,
      expenseByDay: expenses,
      months: periods ?? [_period(2026, 9), _period(2026, 10)],
      currencyCode: 'PHP',
    );

    test('buckets day totals into month periods', () {
      final view = buildBars(
        [_day(10, totalMinor: 3000), _day(20, totalMinor: 5000)],
        [_day(12, totalMinor: 1000)],
      );
      expect(view.buckets, hasLength(2));
      expect(view.buckets[0].expenseMinor, 8000);
      expect(view.buckets[0].incomeMinor, 1000);
      expect(view.buckets[0].netMinor, -7000);
      expect(view.buckets[1].expenseMinor, 0);
      expect(view.buckets[1].incomeMinor, 0);
    });

    test('other currencies are excluded from the bars', () {
      final view = buildBars(
        [
          _day(10, totalMinor: 3000),
          _day(11, currency: 'USD', totalMinor: 999),
        ],
        const [],
        [_period(2026, 9)],
      );
      expect(view.buckets.single.expenseMinor, 3000);
    });

    test('isEmpty when every bucket is zero', () {
      final view = buildBars(const [], const [], [_period(2026, 9)]);
      expect(view.isEmpty, isTrue);
    });
  });

  group('buildDailySpendView', () {
    DailySpendView buildSpend(List<DayTotal> days, DatePeriod period) =>
        buildDailySpendView(
          expenseByDay: days,
          period: period,
          currencyCode: 'PHP',
        );

    test('zero-fills days with no spend', () {
      final view = buildSpend([
        _day(2, totalMinor: 1500),
        _day(4, totalMinor: 2500),
      ], DatePeriod(start: DateTime(2026, 9), end: DateTime(2026, 9, 5)));
      expect(view.points.map((p) => p.spendMinor), [0, 1500, 0, 2500, 0]);
      expect(view.points.first.date, DateTime(2026, 9));
      expect(view.points.last.date, DateTime(2026, 9, 5));
      expect(view.isEmpty, isFalse);
    });

    test('multiple totals on the same day are summed', () {
      final view = buildSpend([
        _day(2, totalMinor: 1500),
        _day(2, totalMinor: 500),
      ], DatePeriod(start: DateTime(2026, 9), end: DateTime(2026, 9, 3)));
      expect(view.points[1].spendMinor, 2000);
    });

    test('isEmpty when there is no spend', () {
      final view = buildSpend(
        const [],
        DatePeriod(start: DateTime(2026, 9), end: DateTime(2026, 9, 2)),
      );
      expect(view.isEmpty, isTrue);
    });
  });

  group('buildBudgetOverlay', () {
    BudgetOverlayView buildOverlay(List<DayTotal> days, int budgetMinor) =>
        buildBudgetOverlay(
          budgetId: 'b-1',
          budgetName: 'Food',
          currencyCode: 'PHP',
          period: DatePeriod(
            start: DateTime(2026, 9),
            end: DateTime(2026, 9, 4),
          ),
          budgetEffectiveMinor: budgetMinor,
          expenseByDay: days,
        );

    List<int> cumulative(BudgetOverlayView view) =>
        view.points.map((p) => p.cumulativeSpendMinor).toList();

    test('cumulative line accumulates daily spend, budget line is flat', () {
      final view = buildOverlay([
        _day(1, totalMinor: 1000),
        _day(3, totalMinor: 2000),
      ], 5000);
      expect(cumulative(view), [1000, 1000, 3000, 3000]);
      expect(view.budgetLineMinor, 5000);
      expect(view.spentTotalMinor, 3000);
      expect(view.overBudget, isFalse);
    });

    test('overBudget is true when spend exceeds the budget', () {
      final view = buildOverlay([_day(1, totalMinor: 9000)], 5000);
      expect(view.overBudget, isTrue);
    });

    test('other currencies do not accumulate', () {
      final view = buildOverlay([
        _day(1, totalMinor: 1000),
        _day(1, currency: 'USD', totalMinor: 99999),
      ], 5000);
      expect(cumulative(view), [1000, 1000, 1000, 1000]);
    });
  });
}
