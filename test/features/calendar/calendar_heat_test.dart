import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/calendar/domain/calendar_heat.dart';
import 'package:flutter_test/flutter_test.dart';

final DatePeriod _september = customPeriod(
  DateTime(2026, 9),
  DateTime(2026, 9, 30),
);

DayTotal _day(int day, String currency, int total, int count) => DayTotal(
  day: DateTime(2026, 9, day),
  currencyCode: currency,
  totalMinor: total,
  count: count,
);

void main() {
  group('heatBucket', () {
    test('returns 0 when the month maximum is zero (empty month)', () {
      expect(heatBucket(totalMinor: 0, maxTotalMinor: 0), 0);
      expect(heatBucket(totalMinor: 5000, maxTotalMinor: 0), 0);
    });

    test('returns 0 for a zero day even when the month has spend', () {
      expect(heatBucket(totalMinor: 0, maxTotalMinor: 10000), 0);
    });

    test('returns the top bucket for the busiest day', () {
      expect(
        heatBucket(totalMinor: 10000, maxTotalMinor: 10000),
        maxHeatBucket,
      );
      expect(maxHeatBucket, 4);
    });

    test('scales linearly with exact integer math', () {
      // (total * 4) ~/ max, truncated — no floating point anywhere.
      expect(heatBucket(totalMinor: 2500, maxTotalMinor: 10000), 1);
      expect(heatBucket(totalMinor: 5000, maxTotalMinor: 10000), 2);
      expect(heatBucket(totalMinor: 7500, maxTotalMinor: 10000), 3);
      // 9999 * 4 = 39996; 39996 ~/ 10000 = 3 (truncation, not rounding).
      expect(heatBucket(totalMinor: 9999, maxTotalMinor: 10000), 3);
      // Tiny spend against a huge max reads no heat, like an empty day.
      expect(heatBucket(totalMinor: 1, maxTotalMinor: 1000000), 0);
    });

    test('clamps out-of-range inputs to the valid bucket range', () {
      expect(
        heatBucket(totalMinor: 20000, maxTotalMinor: 10000),
        maxHeatBucket,
      );
      expect(heatBucket(totalMinor: -5, maxTotalMinor: 10000), 0);
      expect(heatBucket(totalMinor: 5000, maxTotalMinor: -10000), 0);
    });
  });

  group('heatAlpha', () {
    test('maps buckets to the 0–255 alpha channel with integer math', () {
      expect(heatAlpha(0), 0);
      expect(heatAlpha(4), 255);
      // 1 * 255 ~/ 4 = 63; 2 * 255 ~/ 4 = 127; 3 * 255 ~/ 4 = 191.
      expect(heatAlpha(1), 63);
      expect(heatAlpha(2), 127);
      expect(heatAlpha(3), 191);
    });

    test('clamps out-of-range buckets', () {
      expect(heatAlpha(-2), 0);
      expect(heatAlpha(99), 255);
    });
  });

  group('buildCalendarMonthView', () {
    test('zero-fills days with no rows and orders oldest first', () {
      final view = buildCalendarMonthView(
        month: _september,
        currencyCode: 'PHP',
        expenseByDay: [_day(5, 'PHP', 10000, 2)],
        incomeByDay: const [],
        transferByDay: const [],
      );
      expect(view.days.length, 30);
      expect(view.days.first.day, DateTime(2026, 9));
      expect(view.days.last.day, DateTime(2026, 9, 30));
      final sep5 = view.days[4];
      expect(sep5.expenseMinor, 10000);
      expect(sep5.expenseCount, 2);
      expect(sep5.incomeCount, 0);
      expect(sep5.transferCount, 0);
      expect(view.days[0].hasTransactions, isFalse);
      expect(view.maxExpenseMinor, 10000);
      expect(view.hasTransactions, isTrue);
    });

    test('merges per-type counts into each day', () {
      final view = buildCalendarMonthView(
        month: _september,
        currencyCode: 'PHP',
        expenseByDay: [_day(6, 'PHP', 25000, 2)],
        incomeByDay: [_day(6, 'PHP', 100000, 1)],
        transferByDay: [_day(6, 'PHP', 5000, 1)],
      );
      final sep6 = view.days[5];
      expect(sep6.expenseMinor, 25000);
      expect(sep6.expenseCount, 2);
      expect(sep6.incomeCount, 1);
      expect(sep6.transferCount, 1);
      // Heat is expense-only: income and transfers never feed it.
      expect(view.maxExpenseMinor, 25000);
      expect(view.heatBucketFor(sep6), maxHeatBucket);
    });

    test('ignores other currencies, never converting', () {
      final view = buildCalendarMonthView(
        month: _september,
        currencyCode: 'PHP',
        expenseByDay: [_day(6, 'USD', 8000, 1), _day(7, 'PHP', 4000, 1)],
        incomeByDay: const [],
        transferByDay: const [],
      );
      expect(view.days[5].expenseMinor, 0);
      expect(view.days[5].hasTransactions, isFalse);
      expect(view.days[6].expenseMinor, 4000);
      expect(view.maxExpenseMinor, 4000);
    });

    test('sums duplicate same-day rows', () {
      final view = buildCalendarMonthView(
        month: _september,
        currencyCode: 'PHP',
        expenseByDay: [_day(5, 'PHP', 10000, 2), _day(5, 'PHP', 5000, 1)],
        incomeByDay: const [],
        transferByDay: const [],
      );
      expect(view.days[4].expenseMinor, 15000);
      expect(view.days[4].expenseCount, 3);
    });

    test('empty inputs produce an empty month with zero max', () {
      final view = buildCalendarMonthView(
        month: _september,
        currencyCode: 'PHP',
        expenseByDay: const [],
        incomeByDay: const [],
        transferByDay: const [],
      );
      expect(view.days.length, 30);
      expect(view.maxExpenseMinor, 0);
      expect(view.hasTransactions, isFalse);
      // Zero max → every day reads bucket 0, no division by zero.
      for (final day in view.days) {
        expect(view.heatBucketFor(day), 0);
      }
    });

    test('covers an anchored month-start-day window, not calendar months', () {
      final anchored = customPeriod(
        DateTime(2026, 9, 15),
        DateTime(2026, 10, 14),
      );
      final view = buildCalendarMonthView(
        month: anchored,
        currencyCode: 'PHP',
        expenseByDay: [
          DayTotal(
            day: DateTime(2026, 10, 2),
            currencyCode: 'PHP',
            totalMinor: 9000,
            count: 1,
          ),
        ],
        incomeByDay: const [],
        transferByDay: const [],
      );
      expect(view.days.length, 30);
      expect(view.days.first.day, DateTime(2026, 9, 15));
      expect(view.days.last.day, DateTime(2026, 10, 14));
      expect(view.days[17].expenseMinor, 9000);
    });

    test('heat buckets spread across the month relative to the max day', () {
      final view = buildCalendarMonthView(
        month: _september,
        currencyCode: 'PHP',
        expenseByDay: [
          _day(1, 'PHP', 10000, 1),
          _day(2, 'PHP', 5000, 1),
          _day(3, 'PHP', 2500, 1),
        ],
        incomeByDay: const [],
        transferByDay: const [],
      );
      expect(view.heatBucketFor(view.days[0]), 4);
      expect(view.heatBucketFor(view.days[1]), 2);
      expect(view.heatBucketFor(view.days[2]), 1);
      expect(view.heatBucketFor(view.days[3]), 0);
    });
  });

  group('CalendarDay value object', () {
    test('equality and hashCode', () {
      final a = CalendarDay(
        day: DateTime(2026, 9, 5),
        expenseMinor: 10000,
        expenseCount: 2,
        incomeCount: 1,
        transferCount: 0,
      );
      final b = CalendarDay(
        day: DateTime(2026, 9, 5),
        expenseMinor: 10000,
        expenseCount: 2,
        incomeCount: 1,
        transferCount: 0,
      );
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      final different = CalendarDay(
        day: DateTime(2026, 9, 5),
        expenseMinor: 10000,
        expenseCount: 2,
        incomeCount: 1,
        transferCount: 1,
      );
      expect(a, isNot(equals(different)));
    });

    test('toString names the day and counts', () {
      final day = CalendarDay(
        day: DateTime(2026, 9, 5),
        expenseMinor: 10000,
        expenseCount: 2,
        incomeCount: 1,
        transferCount: 0,
      );
      expect(day.toString(), contains('expense=10000×2'));
    });

    test('hasTransactions is true when any count is positive', () {
      CalendarDay d({int e = 0, int i = 0, int t = 0}) => CalendarDay(
        day: DateTime(2026, 9, 5),
        expenseMinor: 0,
        expenseCount: e,
        incomeCount: i,
        transferCount: t,
      );
      expect(d().hasTransactions, isFalse);
      expect(d(e: 1).hasTransactions, isTrue);
      expect(d(i: 1).hasTransactions, isTrue);
      expect(d(t: 1).hasTransactions, isTrue);
    });
  });
}
