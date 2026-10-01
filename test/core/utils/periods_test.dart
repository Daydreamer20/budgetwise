import 'package:budgetwise/core/utils/periods.dart';
import 'package:flutter_test/flutter_test.dart';

/// Calendar day after [date], mirroring the library's DST-safe arithmetic.
DateTime _nextDay(DateTime date) =>
    DateTime(date.year, date.month, date.day + 1);

void main() {
  group('monthlyPeriod', () {
    test('standard calendar month', () {
      final period = monthlyPeriod(DateTime(2024, 1, 15));
      expect(period.start, DateTime(2024));
      expect(period.end, DateTime(2024, 1, 31));
      expect(period.dayCount, 31);
    });

    test('first and last day of the month belong to it', () {
      expect(
        monthlyPeriod(DateTime(2024, 3)),
        DatePeriod(start: DateTime(2024, 3), end: DateTime(2024, 3, 31)),
      );
      expect(
        monthlyPeriod(DateTime(2024, 3, 31)),
        DatePeriod(start: DateTime(2024, 3), end: DateTime(2024, 3, 31)),
      );
    });

    test('leap-year February has 29 days', () {
      final period = monthlyPeriod(DateTime(2024, 2, 15));
      expect(period.start, DateTime(2024, 2));
      expect(period.end, DateTime(2024, 2, 29));
      expect(period.dayCount, 29);
    });

    test('common-year February has 28 days', () {
      final period = monthlyPeriod(DateTime(2023, 2, 15));
      expect(period.end, DateTime(2023, 2, 28));
      expect(period.dayCount, 28);
    });

    test('Feb 29 exists only in leap years', () {
      final leap = monthlyPeriod(DateTime(2024, 2, 29));
      expect(leap.end, DateTime(2024, 2, 29));
      expect(leap.contains(DateTime(2024, 2, 29)), isTrue);
    });

    test('month start day 25 splits the calendar month', () {
      expect(
        monthlyPeriod(DateTime(2024, 1, 10), monthStartDay: 25),
        DatePeriod(start: DateTime(2023, 12, 25), end: DateTime(2024, 1, 24)),
      );
      expect(
        monthlyPeriod(DateTime(2024, 1, 25), monthStartDay: 25),
        DatePeriod(start: DateTime(2024, 1, 25), end: DateTime(2024, 2, 24)),
      );
      expect(
        monthlyPeriod(DateTime(2024, 2, 29), monthStartDay: 25),
        DatePeriod(start: DateTime(2024, 2, 25), end: DateTime(2024, 3, 24)),
      );
    });

    test('month start day 31 clamps in short months', () {
      // Feb 2023 (non-leap): period started Jan 31, ends Feb 27.
      expect(
        monthlyPeriod(DateTime(2023, 2, 15), monthStartDay: 31),
        DatePeriod(start: DateTime(2023, 1, 31), end: DateTime(2023, 2, 27)),
      );
      // Feb 2024 (leap): Feb 29 is the clamped start.
      expect(
        monthlyPeriod(DateTime(2024, 2, 29), monthStartDay: 31),
        DatePeriod(start: DateTime(2024, 2, 29), end: DateTime(2024, 3, 30)),
      );
      // April (30 days): period started Mar 31.
      expect(
        monthlyPeriod(DateTime(2024, 4, 15), monthStartDay: 31),
        DatePeriod(start: DateTime(2024, 3, 31), end: DateTime(2024, 4, 29)),
      );
    });

    test('spans the year boundary', () {
      expect(
        monthlyPeriod(DateTime(2024, 1, 5), monthStartDay: 25),
        DatePeriod(start: DateTime(2023, 12, 25), end: DateTime(2024, 1, 24)),
      );
      expect(
        monthlyPeriod(DateTime(2023, 12, 31)),
        DatePeriod(start: DateTime(2023, 12), end: DateTime(2023, 12, 31)),
      );
    });

    test('throws for an invalid month start day', () {
      expect(
        () => monthlyPeriod(DateTime(2024), monthStartDay: 0),
        throwsRangeError,
      );
      expect(
        () => monthlyPeriod(DateTime(2024), monthStartDay: 32),
        throwsRangeError,
      );
    });

    test('every date is contained in its own period (property)', () {
      for (final startDay in [1, 15, 25, 28, 31]) {
        var date = DateTime(2023);
        for (var i = 0; i < 800; i++) {
          final period = monthlyPeriod(date, monthStartDay: startDay);
          expect(
            period.contains(date),
            isTrue,
            reason: '$date with monthStartDay $startDay -> $period',
          );
          date = _nextDay(date);
        }
      }
    });
  });

  group('weeklyPeriod', () {
    test('Monday-start week', () {
      // 2024-01-15 is a Monday.
      expect(
        weeklyPeriod(DateTime(2024, 1, 17)),
        DatePeriod(start: DateTime(2024, 1, 15), end: DateTime(2024, 1, 21)),
      );
      expect(
        weeklyPeriod(DateTime(2024, 1, 15)),
        DatePeriod(start: DateTime(2024, 1, 15), end: DateTime(2024, 1, 21)),
      );
      expect(
        weeklyPeriod(DateTime(2024, 1, 21)),
        DatePeriod(start: DateTime(2024, 1, 15), end: DateTime(2024, 1, 21)),
      );
    });

    test('Sunday-start week', () {
      expect(
        weeklyPeriod(DateTime(2024, 1, 17), weekStart: DateTime.sunday),
        DatePeriod(start: DateTime(2024, 1, 14), end: DateTime(2024, 1, 20)),
      );
    });

    test('week spanning a month boundary', () {
      // 2024-01-01 is a Monday.
      expect(
        weeklyPeriod(DateTime(2024)),
        DatePeriod(start: DateTime(2024), end: DateTime(2024, 1, 7)),
      );
    });

    test('week spanning the year boundary', () {
      // 2023-12-31 is a Sunday.
      expect(
        weeklyPeriod(DateTime(2023, 12, 31)),
        DatePeriod(start: DateTime(2023, 12, 25), end: DateTime(2023, 12, 31)),
      );
      expect(
        weeklyPeriod(DateTime(2024)),
        DatePeriod(start: DateTime(2024), end: DateTime(2024, 1, 7)),
      );
    });

    test('every week has exactly 7 days (property over a year)', () {
      var date = DateTime(2024);
      for (var i = 0; i < 366; i++) {
        final period = weeklyPeriod(date);
        expect(period.dayCount, 7, reason: '$date -> $period');
        expect(period.contains(date), isTrue);
        date = _nextDay(date);
      }
    });

    test('throws for an invalid week start', () {
      expect(
        () => weeklyPeriod(DateTime(2024), weekStart: 0),
        throwsRangeError,
      );
      expect(
        () => weeklyPeriod(DateTime(2024), weekStart: 8),
        throwsRangeError,
      );
    });
  });

  group('customPeriod', () {
    test('keeps exact bounds and strips time-of-day', () {
      final period = customPeriod(
        DateTime(2024, 3, 5, 14, 30),
        DateTime(2024, 3, 10, 9, 15),
      );
      expect(period.start, DateTime(2024, 3, 5));
      expect(period.end, DateTime(2024, 3, 10));
      expect(period.dayCount, 6);
    });

    test('single-day period', () {
      final period = customPeriod(DateTime(2024, 5), DateTime(2024, 5));
      expect(period.dayCount, 1);
      expect(period.contains(DateTime(2024, 5, 1, 23, 59)), isTrue);
    });

    test('throws when start is after end', () {
      expect(
        () => customPeriod(DateTime(2024, 3, 10), DateTime(2024, 3, 5)),
        throwsArgumentError,
      );
    });
  });

  group('navigation', () {
    test('monthly next/previous are inverses (property)', () {
      for (final startDay in [1, 15, 25, 28, 31]) {
        var period = monthlyPeriod(
          DateTime(2023, 6, 15),
          monthStartDay: startDay,
        );
        for (var i = 0; i < 30; i++) {
          final next = nextMonthlyPeriod(period, monthStartDay: startDay);
          expect(previousMonthlyPeriod(next, monthStartDay: startDay), period);
          period = next;
        }
      }
    });

    test('monthly periods are contiguous (property)', () {
      for (final startDay in [1, 25, 31]) {
        var period = monthlyPeriod(
          DateTime(2023, 1, 15),
          monthStartDay: startDay,
        );
        for (var i = 0; i < 24; i++) {
          final next = nextMonthlyPeriod(period, monthStartDay: startDay);
          expect(next.start, _nextDay(period.end));
          period = next;
        }
      }
    });

    test('monthly navigation across the year boundary', () {
      final december = monthlyPeriod(DateTime(2023, 12, 15));
      expect(
        nextMonthlyPeriod(december),
        DatePeriod(start: DateTime(2024), end: DateTime(2024, 1, 31)),
      );
      expect(previousMonthlyPeriod(december).end, DateTime(2023, 11, 30));
    });

    test('weekly next/previous are inverses and contiguous', () {
      var period = weeklyPeriod(DateTime(2024, 2, 14));
      for (var i = 0; i < 60; i++) {
        final next = nextWeeklyPeriod(period);
        expect(next.start, _nextDay(period.end));
        expect(previousWeeklyPeriod(next), period);
        period = next;
      }
    });
  });

  group('DatePeriod', () {
    test('contains is inclusive of both bounds', () {
      final period = DatePeriod(
        start: DateTime(2024),
        end: DateTime(2024, 1, 31),
      );
      expect(period.contains(DateTime(2024)), isTrue);
      expect(period.contains(DateTime(2024, 1, 31)), isTrue);
      expect(period.contains(DateTime(2023, 12, 31)), isFalse);
      expect(period.contains(DateTime(2024, 2)), isFalse);
    });

    test('contains ignores time-of-day', () {
      final period = DatePeriod(
        start: DateTime(2024),
        end: DateTime(2024, 1, 31),
      );
      expect(period.contains(DateTime(2024, 1, 15, 23, 59, 59)), isTrue);
    });

    test('equality and toString', () {
      final a = DatePeriod(start: DateTime(2024), end: DateTime(2024, 1, 31));
      final b = DatePeriod(start: DateTime(2024), end: DateTime(2024, 1, 31));
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.toString(), '2024-01-01..2024-01-31');
    });

    test('daysInMonth', () {
      expect(daysInMonth(2024, 2), 29);
      expect(daysInMonth(2023, 2), 28);
      expect(daysInMonth(2024, 4), 30);
      expect(daysInMonth(2024, 12), 31);
    });
  });

  group('daylight saving time', () {
    // These assertions hold in every time zone; run the suite with
    // TZ=America/New_York (or another DST zone) to exercise the
    // spring-forward and fall-back transitions.
    test('week containing spring-forward has 7 days', () {
      // US DST 2024: 2024-03-10.
      final period = weeklyPeriod(DateTime(2024, 3, 10));
      expect(period.start, DateTime(2024, 3, 4));
      expect(period.end, DateTime(2024, 3, 10));
      expect(period.dayCount, 7);
    });

    test('week containing fall-back has 7 days', () {
      // US DST 2024: 2024-11-03.
      final period = weeklyPeriod(DateTime(2024, 11, 3));
      expect(period.start, DateTime(2024, 10, 28));
      expect(period.end, DateTime(2024, 11, 3));
      expect(period.dayCount, 7);
    });

    test('months containing transitions keep their day counts', () {
      expect(monthlyPeriod(DateTime(2024, 3, 15)).dayCount, 31);
      expect(monthlyPeriod(DateTime(2024, 11, 15)).dayCount, 30);
    });

    test('monthly navigation across fall-back stays contiguous', () {
      final october = monthlyPeriod(DateTime(2024, 10, 15));
      final november = nextMonthlyPeriod(october);
      expect(november.start, DateTime(2024, 11));
      expect(november.end, DateTime(2024, 11, 30));
      expect(november.start, _nextDay(october.end));
    });
  });

  group('monthlyPeriodsCovering', () {
    test('window inside one month covers one period', () {
      final window = DatePeriod(
        start: DateTime(2026, 9, 10),
        end: DateTime(2026, 9, 20),
      );
      final months = monthlyPeriodsCovering(window);
      expect(months, [
        DatePeriod(start: DateTime(2026, 9), end: DateTime(2026, 9, 30)),
      ]);
    });

    test('window spanning three months covers three periods', () {
      final window = DatePeriod(
        start: DateTime(2026, 8, 15),
        end: DateTime(2026, 10, 5),
      );
      final months = monthlyPeriodsCovering(window);
      expect(months, [
        DatePeriod(start: DateTime(2026, 8), end: DateTime(2026, 8, 31)),
        DatePeriod(start: DateTime(2026, 9), end: DateTime(2026, 9, 30)),
        DatePeriod(start: DateTime(2026, 10), end: DateTime(2026, 10, 31)),
      ]);
    });

    test('honors the month-start day', () {
      final window = DatePeriod(
        start: DateTime(2026, 8, 20),
        end: DateTime(2026, 9, 10),
      );
      final months = monthlyPeriodsCovering(window, monthStartDay: 15);
      expect(months, [
        DatePeriod(start: DateTime(2026, 8, 15), end: DateTime(2026, 9, 14)),
      ]);
    });
  });

  group('previousEqualPeriod', () {
    test('single whole month shifts back one month', () {
      final september = DatePeriod(
        start: DateTime(2026, 9),
        end: DateTime(2026, 9, 30),
      );
      expect(
        previousEqualPeriod(september),
        DatePeriod(start: DateTime(2026, 8), end: DateTime(2026, 8, 31)),
      );
    });

    test('three whole months shift back three months', () {
      final window = DatePeriod(
        start: DateTime(2026, 7),
        end: DateTime(2026, 9, 30),
      );
      expect(
        previousEqualPeriod(window),
        DatePeriod(start: DateTime(2026, 4), end: DateTime(2026, 6, 30)),
      );
    });

    test('month-start-day windows stay aligned', () {
      final window = DatePeriod(
        start: DateTime(2026, 8, 15),
        end: DateTime(2026, 9, 14),
      );
      expect(
        previousEqualPeriod(window, monthStartDay: 15),
        DatePeriod(start: DateTime(2026, 7, 15), end: DateTime(2026, 8, 14)),
      );
    });

    test('custom range shifts back by its own day count', () {
      final window = DatePeriod(
        start: DateTime(2026, 9, 10),
        end: DateTime(2026, 9, 20),
      );
      final previous = previousEqualPeriod(window);
      expect(previous.dayCount, window.dayCount);
      expect(previous.end, DateTime(2026, 9, 9));
      expect(previous.start, DateTime(2026, 8, 30));
    });

    test('single custom day maps to the day before', () {
      final window = DatePeriod(
        start: DateTime(2026, 9, 15),
        end: DateTime(2026, 9, 15),
      );
      expect(
        previousEqualPeriod(window),
        DatePeriod(start: DateTime(2026, 9, 14), end: DateTime(2026, 9, 14)),
      );
    });
  });

  group('samePeriodLastYear', () {
    test('whole month shifts back one year', () {
      final september = DatePeriod(
        start: DateTime(2026, 9),
        end: DateTime(2026, 9, 30),
      );
      expect(
        samePeriodLastYear(september),
        DatePeriod(start: DateTime(2025, 9), end: DateTime(2025, 9, 30)),
      );
    });

    test('month-start-day windows stay aligned across the year', () {
      final window = DatePeriod(
        start: DateTime(2026, 2, 15),
        end: DateTime(2026, 3, 14),
      );
      expect(
        samePeriodLastYear(window, monthStartDay: 15),
        DatePeriod(start: DateTime(2025, 2, 15), end: DateTime(2025, 3, 14)),
      );
    });

    test('clamped month-start days re-derive correctly', () {
      // Month-start day 31 in leap-year February: the Jan 31 – Feb 28
      // 2024 window shifts to Jan 31 – Feb 27 2023 (2023 is not a leap
      // year), not to a two-month span.
      expect(
        samePeriodLastYear(
          DatePeriod(start: DateTime(2024, 1, 31), end: DateTime(2024, 2, 28)),
          monthStartDay: 31,
        ),
        DatePeriod(start: DateTime(2023, 1, 31), end: DateTime(2023, 2, 27)),
      );
    });

    test('custom range shifts calendar dates with day clamping', () {
      final window = DatePeriod(
        start: DateTime(2026, 9, 10),
        end: DateTime(2026, 9, 20),
      );
      expect(
        samePeriodLastYear(window),
        DatePeriod(start: DateTime(2025, 9, 10), end: DateTime(2025, 9, 20)),
      );
      // Feb 29 has no counterpart in a non-leap year.
      final leap = DatePeriod(
        start: DateTime(2024, 2, 28),
        end: DateTime(2024, 2, 29),
      );
      expect(
        samePeriodLastYear(leap),
        DatePeriod(start: DateTime(2023, 2, 28), end: DateTime(2023, 2, 28)),
      );
    });
  });
}
