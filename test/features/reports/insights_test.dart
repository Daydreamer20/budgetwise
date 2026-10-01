import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/reports/domain/insights.dart';
import 'package:flutter_test/flutter_test.dart';

final DatePeriod _september = customPeriod(
  DateTime(2026, 9),
  DateTime(2026, 9, 30),
);

CategoryTotal _category(
  String name,
  int totalMinor, {
  String currency = 'USD',
  int count = 1,
}) => CategoryTotal(
  categoryId: name,
  categoryName: name,
  currencyCode: currency,
  totalMinor: totalMinor,
  count: count,
);

DayTotal _day(int day, int totalMinor, {String currency = 'USD'}) => DayTotal(
  day: DateTime(2026, 9, day),
  currencyCode: currency,
  totalMinor: totalMinor,
  count: 1,
);

LargestTransaction _largest(
  int amountMinor, {
  String? payee,
  String currency = 'USD',
}) => LargestTransaction(
  transactionId: 't-$amountMinor',
  amountMinor: amountMinor,
  currencyCode: currency,
  occurredAt: DateTime(2026, 9, 6),
  payee: payee,
);

void main() {
  group('averageDailySpend', () {
    test('divides the total by the day count', () {
      // 10000 over the 30 days of September 2026.
      expect(
        averageDailySpend(
          expenseByDay: [_day(5, 10000)],
          period: _september,
          currencyCode: 'USD',
        ),
        333,
      );
    });

    test('rounds half-up with exact integer math', () {
      // 62.5 -> 63, 62.25 -> 62, 2.5 -> 3, 1.5 -> 2. September 2026 has
      // 30 days.
      expect(
        averageDailySpend(
          expenseByDay: [_day(1, 1875)],
          period: _september,
          currencyCode: 'USD',
        ),
        63,
      );
      expect(
        averageDailySpend(
          expenseByDay: [_day(1, 1867)],
          period: _september,
          currencyCode: 'USD',
        ),
        62,
      );
      expect(
        averageDailySpend(
          expenseByDay: [_day(1, 75)],
          period: _september,
          currencyCode: 'USD',
        ),
        3,
      );
      expect(
        averageDailySpend(
          expenseByDay: [_day(1, 45)],
          period: _september,
          currencyCode: 'USD',
        ),
        2,
      );
    });

    test('returns 0 for an empty period', () {
      expect(
        averageDailySpend(
          expenseByDay: const [],
          period: _september,
          currencyCode: 'USD',
        ),
        0,
      );
    });

    test('returns 0 for a degenerate zero-day period', () {
      final degenerate = DatePeriod(
        start: DateTime(2026, 9, 2),
        end: DateTime(2026, 9),
      );
      expect(degenerate.dayCount, 0);
      expect(
        averageDailySpend(
          expenseByDay: [_day(1, 10000)],
          period: degenerate,
          currencyCode: 'USD',
        ),
        0,
      );
    });

    test('counts only the requested currency', () {
      expect(
        averageDailySpend(
          expenseByDay: [
            _day(5, 30000),
            _day(6, 90000, currency: 'PHP'),
          ],
          period: _september,
          currencyCode: 'USD',
        ),
        1000,
      );
    });

    test('single transaction spreads over the whole period', () {
      final tenDays = customPeriod(DateTime(2026, 9), DateTime(2026, 9, 10));
      expect(
        averageDailySpend(
          expenseByDay: [_day(3, 5000)],
          period: tenDays,
          currencyCode: 'USD',
        ),
        500,
      );
    });
  });

  group('topCategoryBySpend', () {
    test('picks the highest-spending category', () {
      final top = topCategoryBySpend(
        expenseByCategory: [
          _category('Transport', 4000),
          _category('Food', 6000),
        ],
        currencyCode: 'USD',
      );
      expect(top?.categoryName, 'Food');
      expect(top?.totalMinor, 6000);
    });

    test('ties resolve to the first row in DAO order', () {
      // The DAO orders by total DESC, name ASC — ties are alphabetical.
      final top = topCategoryBySpend(
        expenseByCategory: [
          _category('Food', 5000),
          _category('Transport', 5000),
        ],
        currencyCode: 'USD',
      );
      expect(top?.categoryName, 'Food');
    });

    test('returns null when nothing matches', () {
      expect(
        topCategoryBySpend(expenseByCategory: const [], currencyCode: 'USD'),
        isNull,
      );
      expect(
        topCategoryBySpend(
          expenseByCategory: [_category('Food', 5000, currency: 'PHP')],
          currencyCode: 'USD',
        ),
        isNull,
      );
    });
  });

  group('busiestDay', () {
    test('picks the highest-spending day', () {
      final busy = busiestDay(
        expenseByDay: [_day(5, 2000), _day(6, 8000)],
        currencyCode: 'USD',
      );
      expect(busy?.day, DateTime(2026, 9, 6));
      expect(busy?.totalMinor, 8000);
    });

    test('ties resolve to the earliest day in DAO order', () {
      // The DAO orders days ascending, so the first-seen row is the
      // earliest one.
      final busy = busiestDay(
        expenseByDay: [_day(5, 8000), _day(6, 8000)],
        currencyCode: 'USD',
      );
      expect(busy?.day, DateTime(2026, 9, 5));
    });

    test('returns null when nothing matches', () {
      expect(busiestDay(expenseByDay: const [], currencyCode: 'USD'), isNull);
      expect(
        busiestDay(
          expenseByDay: [_day(5, 2000, currency: 'PHP')],
          currencyCode: 'USD',
        ),
        isNull,
      );
    });
  });

  group('buildInsightsView', () {
    test('builds all four insights from pre-aggregated data', () {
      final view = buildInsightsView(
        expenseByCategory: [
          _category('Transport', 4000),
          _category('Food', 6000),
        ],
        expenseByDay: [_day(5, 2000), _day(6, 8000)],
        biggestExpense: _largest(5000, payee: 'Jollibee'),
        period: _september,
        currencyCode: 'USD',
      );

      expect(view.isEmpty, isFalse);
      expect(view.currencyCode, 'USD');
      expect(view.period, _september);
      expect(view.averageDailySpendMinor, 333);
      expect(view.biggestExpense?.amountMinor, 5000);
      expect(view.biggestExpense?.payee, 'Jollibee');
      expect(view.topCategory?.categoryName, 'Food');
      expect(view.busiestDay?.day, DateTime(2026, 9, 6));
    });

    test('passes the DAO biggest-expense row through untouched', () {
      final biggest = _largest(12345, payee: 'Hotel', currency: 'PHP');
      final view = buildInsightsView(
        expenseByCategory: const [],
        expenseByDay: const [],
        biggestExpense: biggest,
        period: _september,
        currencyCode: 'PHP',
      );
      expect(identical(view.biggestExpense, biggest), isTrue);
    });

    test('empty inputs yield an empty view with zero average', () {
      final view = buildInsightsView(
        expenseByCategory: const [],
        expenseByDay: const [],
        biggestExpense: null,
        period: _september,
        currencyCode: 'USD',
      );
      expect(view.isEmpty, isTrue);
      expect(view.averageDailySpendMinor, 0);
      expect(view.topCategory, isNull);
      expect(view.busiestDay, isNull);
    });

    test('ignores other currencies in every insight', () {
      final view = buildInsightsView(
        expenseByCategory: [_category('Food', 60000, currency: 'PHP')],
        expenseByDay: [_day(5, 60000, currency: 'PHP')],
        biggestExpense: null,
        period: _september,
        currencyCode: 'USD',
      );
      expect(view.isEmpty, isTrue);
      expect(view.averageDailySpendMinor, 0);
    });
  });
}
