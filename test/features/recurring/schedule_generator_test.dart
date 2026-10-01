import 'package:budgetwise/core/database/tables/recurring_rules.dart';
import 'package:budgetwise/features/recurring/domain/schedule_generator.dart';
import 'package:flutter_test/flutter_test.dart';

RecurrenceSchedule schedule({
  RecurrenceFrequency frequency = RecurrenceFrequency.daily,
  int interval = 1,
  DateTime? start,
  DateTime? endDate,
  int? maxOccurrences,
}) => RecurrenceSchedule(
  frequency: frequency,
  interval: interval,
  startDate: start ?? DateTime(2026),
  endDate: endDate,
  maxOccurrences: maxOccurrences,
);

/// Shorthand for date-only expectations.
DateTime d(int y, int m, int day) => DateTime(y, m, day);

void main() {
  group('occurrenceAt', () {
    test('daily occurrences are consecutive calendar days', () {
      final s = schedule();
      expect(ScheduleGenerator.occurrenceAt(s, 0), d(2026, 1, 1));
      expect(ScheduleGenerator.occurrenceAt(s, 1), d(2026, 1, 2));
      expect(ScheduleGenerator.occurrenceAt(s, 30), d(2026, 1, 31));
      expect(ScheduleGenerator.occurrenceAt(s, 31), d(2026, 2, 1));
    });

    test('daily interval 3 steps every three days', () {
      final s = schedule(interval: 3);
      expect(ScheduleGenerator.occurrenceAt(s, 0), d(2026, 1, 1));
      expect(ScheduleGenerator.occurrenceAt(s, 1), d(2026, 1, 4));
      expect(ScheduleGenerator.occurrenceAt(s, 2), d(2026, 1, 7));
      expect(ScheduleGenerator.occurrenceAt(s, 10), d(2026, 1, 31));
    });

    test('weekly preserves the start weekday', () {
      // 2026-09-30 is a Wednesday.
      final s = schedule(
        frequency: RecurrenceFrequency.weekly,
        start: d(2026, 9, 30),
      );
      for (var i = 0; i < 6; i++) {
        final date = ScheduleGenerator.occurrenceAt(s, i);
        expect(date.weekday, DateTime.wednesday, reason: 'index $i');
      }
      expect(ScheduleGenerator.occurrenceAt(s, 1), d(2026, 10, 7));
    });

    test('biweekly is weekly with interval 2', () {
      final s = schedule(
        frequency: RecurrenceFrequency.weekly,
        interval: 2,
        start: d(2026, 9, 30),
      );
      expect(ScheduleGenerator.occurrenceAt(s, 0), d(2026, 9, 30));
      expect(ScheduleGenerator.occurrenceAt(s, 1), d(2026, 10, 14));
      expect(ScheduleGenerator.occurrenceAt(s, 2), d(2026, 10, 28));
      expect(ScheduleGenerator.occurrenceAt(s, 3), d(2026, 11, 11));
    });

    test('every 3 months keeps the day of month', () {
      final s = schedule(
        frequency: RecurrenceFrequency.monthly,
        interval: 3,
        start: d(2026, 1, 15),
      );
      expect(ScheduleGenerator.occurrenceAt(s, 0), d(2026, 1, 15));
      expect(ScheduleGenerator.occurrenceAt(s, 1), d(2026, 4, 15));
      expect(ScheduleGenerator.occurrenceAt(s, 2), d(2026, 7, 15));
      expect(ScheduleGenerator.occurrenceAt(s, 3), d(2026, 10, 15));
      expect(ScheduleGenerator.occurrenceAt(s, 4), d(2027, 1, 15));
    });

    test('negative index throws', () {
      expect(
        () => ScheduleGenerator.occurrenceAt(schedule(), -1),
        throwsRangeError,
      );
    });
  });

  group('month-end clamping', () {
    test('31st clamps to Feb 28 in a non-leap year, anchor preserved', () {
      final s = schedule(
        frequency: RecurrenceFrequency.monthly,
        start: d(2026, 1, 31),
      );
      expect(ScheduleGenerator.occurrenceAt(s, 0), d(2026, 1, 31));
      expect(ScheduleGenerator.occurrenceAt(s, 1), d(2026, 2, 28));
      // The anchor (31st) is preserved — March is the 31st, not the 28th.
      expect(ScheduleGenerator.occurrenceAt(s, 2), d(2026, 3, 31));
      expect(ScheduleGenerator.occurrenceAt(s, 3), d(2026, 4, 30));
      expect(ScheduleGenerator.occurrenceAt(s, 4), d(2026, 5, 31));
    });

    test('31st clamps to Feb 29 in a leap year', () {
      final s = schedule(
        frequency: RecurrenceFrequency.monthly,
        start: d(2024, 1, 31),
      );
      expect(ScheduleGenerator.occurrenceAt(s, 0), d(2024, 1, 31));
      expect(ScheduleGenerator.occurrenceAt(s, 1), d(2024, 2, 29));
      expect(ScheduleGenerator.occurrenceAt(s, 2), d(2024, 3, 31));
    });

    test('30th never clamps except February', () {
      final s = schedule(
        frequency: RecurrenceFrequency.monthly,
        start: d(2026, 1, 30),
      );
      expect(ScheduleGenerator.occurrenceAt(s, 1), d(2026, 2, 28));
      expect(ScheduleGenerator.occurrenceAt(s, 2), d(2026, 3, 30));
    });
  });

  group('Feb 29 yearly rules', () {
    test('clamps to Feb 28 in non-leap years, back to 29 on leap years', () {
      final s = schedule(
        frequency: RecurrenceFrequency.yearly,
        start: d(2024, 2, 29),
      );
      expect(ScheduleGenerator.occurrenceAt(s, 0), d(2024, 2, 29));
      expect(ScheduleGenerator.occurrenceAt(s, 1), d(2025, 2, 28));
      expect(ScheduleGenerator.occurrenceAt(s, 2), d(2026, 2, 28));
      expect(ScheduleGenerator.occurrenceAt(s, 3), d(2027, 2, 28));
      expect(ScheduleGenerator.occurrenceAt(s, 4), d(2028, 2, 29));
    });

    test('yearly interval 2 from Feb 29', () {
      final s = schedule(
        frequency: RecurrenceFrequency.yearly,
        interval: 2,
        start: d(2024, 2, 29),
      );
      expect(ScheduleGenerator.occurrenceAt(s, 0), d(2024, 2, 29));
      expect(ScheduleGenerator.occurrenceAt(s, 1), d(2026, 2, 28));
      expect(ScheduleGenerator.occurrenceAt(s, 2), d(2028, 2, 29));
    });

    test('ordinary yearly date keeps month and day', () {
      final s = schedule(
        frequency: RecurrenceFrequency.yearly,
        start: d(2026, 5, 17),
      );
      expect(ScheduleGenerator.occurrenceAt(s, 1), d(2027, 5, 17));
      expect(ScheduleGenerator.occurrenceAt(s, 2), d(2028, 5, 17));
    });
  });

  group('end conditions', () {
    test('endDate is inclusive', () {
      final s = schedule(endDate: d(2026, 1, 3));
      final dates = ScheduleGenerator.occurrencesBetween(
        s,
        from: d(2026, 1, 1),
        to: d(2026, 1, 31),
      );
      expect(dates, [d(2026, 1, 1), d(2026, 1, 2), d(2026, 1, 3)]);
      expect(ScheduleGenerator.nextRunAfter(s, d(2026, 1, 2)), d(2026, 1, 3));
      expect(ScheduleGenerator.nextRunAfter(s, d(2026, 1, 3)), isNull);
    });

    test('maxOccurrences stops after exactly N', () {
      final s = schedule(maxOccurrences: 3);
      final dates = ScheduleGenerator.occurrencesBetween(
        s,
        from: d(2026, 1, 1),
        to: d(2027, 1, 1),
      );
      expect(dates, [d(2026, 1, 1), d(2026, 1, 2), d(2026, 1, 3)]);
      expect(ScheduleGenerator.nextRunAfter(s, d(2026, 1, 2)), d(2026, 1, 3));
      expect(ScheduleGenerator.nextRunAfter(s, d(2026, 1, 3)), isNull);
    });

    test('maxOccurrences 1 yields only the start date', () {
      final s = schedule(maxOccurrences: 1);
      expect(
        ScheduleGenerator.occurrencesBetween(
          s,
          from: d(2026, 1, 1),
          to: d(2027, 1, 1),
        ),
        [d(2026, 1, 1)],
      );
      expect(ScheduleGenerator.nextRunAfter(s, d(2026, 1, 1)), isNull);
    });

    test('earlier of endDate and maxOccurrences wins', () {
      final s = schedule(endDate: d(2026, 1, 10), maxOccurrences: 3);
      expect(
        ScheduleGenerator.occurrencesBetween(
          s,
          from: d(2026, 1, 1),
          to: d(2027, 1, 1),
        ),
        [d(2026, 1, 1), d(2026, 1, 2), d(2026, 1, 3)],
      );
      final s2 = schedule(endDate: d(2026, 1, 2), maxOccurrences: 10);
      expect(
        ScheduleGenerator.occurrencesBetween(
          s2,
          from: d(2026, 1, 1),
          to: d(2027, 1, 1),
        ),
        [d(2026, 1, 1), d(2026, 1, 2)],
      );
    });

    test('invalid schedules throw', () {
      expect(
        () => ScheduleGenerator.occurrenceAt(schedule(interval: 0), 0),
        throwsRangeError,
      );
      expect(
        () => ScheduleGenerator.occurrenceAt(schedule(maxOccurrences: 0), 0),
        throwsArgumentError,
      );
      expect(
        () => ScheduleGenerator.occurrenceAt(
          schedule(endDate: d(2025, 12, 31)),
          0,
        ),
        throwsArgumentError,
      );
    });
  });

  group('nextRunAfter', () {
    test('is strictly after the pivot', () {
      final s = schedule(
        frequency: RecurrenceFrequency.weekly,
        start: d(2026, 9, 28),
      );
      // Monday 2026-09-28 itself is not "after" itself.
      expect(ScheduleGenerator.nextRunAfter(s, d(2026, 9, 28)), d(2026, 10, 5));
      expect(ScheduleGenerator.nextRunAfter(s, d(2026, 9, 27)), d(2026, 9, 28));
      // Mid-week pivots land on the next Monday.
      expect(ScheduleGenerator.nextRunAfter(s, d(2026, 9, 30)), d(2026, 10, 5));
    });

    test('unbounded schedule always has a next run', () {
      final s = schedule(frequency: RecurrenceFrequency.monthly);
      expect(ScheduleGenerator.nextRunAfter(s, d(2030, 6, 15)), d(2030, 7, 1));
    });

    test('pivot before the start returns the start date', () {
      final s = schedule(start: d(2026, 5, 1));
      expect(ScheduleGenerator.nextRunAfter(s, d(2026, 1, 1)), d(2026, 5, 1));
    });
  });

  group('occurrencesBetween', () {
    test('empty when to is before from', () {
      expect(
        ScheduleGenerator.occurrencesBetween(
          schedule(),
          from: d(2026, 2, 1),
          to: d(2026, 1, 1),
        ),
        isEmpty,
      );
    });

    test('window before the start yields the start date onward', () {
      final dates = ScheduleGenerator.occurrencesBetween(
        schedule(),
        from: d(2025, 12, 28),
        to: d(2026, 1, 3),
      );
      expect(dates, [d(2026, 1, 1), d(2026, 1, 2), d(2026, 1, 3)]);
    });

    test('monthly window lands on the right day after a long gap', () {
      final s = schedule(
        frequency: RecurrenceFrequency.monthly,
        start: d(2020, 1, 15),
      );
      expect(
        ScheduleGenerator.occurrencesBetween(
          s,
          from: d(2026, 6, 1),
          to: d(2026, 6, 30),
        ),
        [d(2026, 6, 15)],
      );
    });

    test('monthly window with clamped anchor after a long gap', () {
      final s = schedule(
        frequency: RecurrenceFrequency.monthly,
        start: d(2020, 1, 31),
      );
      expect(
        ScheduleGenerator.occurrencesBetween(
          s,
          from: d(2026, 2, 1),
          to: d(2026, 2, 28),
        ),
        [d(2026, 2, 28)],
      );
      expect(
        ScheduleGenerator.occurrencesBetween(
          s,
          from: d(2026, 3, 1),
          to: d(2026, 3, 31),
        ),
        [d(2026, 3, 31)],
      );
    });

    test('yearly window after a long gap', () {
      final s = schedule(
        frequency: RecurrenceFrequency.yearly,
        start: d(2020, 6, 15),
      );
      expect(
        ScheduleGenerator.occurrencesBetween(
          s,
          from: d(2026, 1, 1),
          to: d(2026, 12, 31),
        ),
        [d(2026, 6, 15)],
      );
    });

    test('weekly window after a long gap', () {
      final s = schedule(
        frequency: RecurrenceFrequency.weekly,
        start: d(2024, 1, 1), // a Monday
      );
      final dates = ScheduleGenerator.occurrencesBetween(
        s,
        from: d(2026, 9, 28),
        to: d(2026, 10, 11),
      );
      expect(dates, [d(2026, 9, 28), d(2026, 10, 5)]);
      for (final date in dates) {
        expect(date.weekday, DateTime.monday);
      }
    });

    test('occurrences are strictly increasing', () {
      for (final frequency in RecurrenceFrequency.values) {
        final s = schedule(frequency: frequency, interval: 2);
        var previous = ScheduleGenerator.occurrenceAt(s, 0);
        for (var i = 1; i < 30; i++) {
          final date = ScheduleGenerator.occurrenceAt(s, i);
          expect(date.isAfter(previous), isTrue, reason: '$frequency $i');
          previous = date;
        }
      }
    });
  });

  group('missedOccurrences (catch-up)', () {
    test('daily catch-up across many missed days', () {
      final s = schedule(start: d(2025, 1, 1));
      final missed = ScheduleGenerator.missedOccurrences(
        schedule: s,
        lastRunAt: d(2025, 1, 1),
        now: d(2026, 1, 1),
      );
      // 2025 is not a leap year: Jan 2 2025 .. Jan 1 2026 = 365 dates.
      expect(missed, hasLength(365));
      expect(missed.first, d(2025, 1, 2));
      expect(missed.last, d(2026, 1, 1));
      // No gaps, no duplicates.
      for (var i = 1; i < missed.length; i++) {
        final diff =
            DateTime.utc(
              missed[i].year,
              missed[i].month,
              missed[i].day,
            ).difference(
              DateTime.utc(
                missed[i - 1].year,
                missed[i - 1].month,
                missed[i - 1].day,
              ),
            );
        expect(diff.inDays, 1, reason: 'gap at index $i');
      }
    });

    test('occurrence on lastRunAt date is already processed', () {
      final s = schedule(start: d(2026, 1, 1));
      final missed = ScheduleGenerator.missedOccurrences(
        schedule: s,
        lastRunAt: DateTime(2026, 1, 5, 18, 30),
        now: d(2026, 1, 10),
      );
      expect(missed, [
        d(2026, 1, 6),
        d(2026, 1, 7),
        d(2026, 1, 8),
        d(2026, 1, 9),
        d(2026, 1, 10),
      ]);
    });

    test('same-day re-run is empty (idempotent)', () {
      final s = schedule(start: d(2026, 1, 1));
      expect(
        ScheduleGenerator.missedOccurrences(
          schedule: s,
          lastRunAt: DateTime(2026, 1, 10, 9),
          now: DateTime(2026, 1, 10, 18),
        ),
        isEmpty,
      );
    });

    test('empty when now is before the start', () {
      final s = schedule(start: d(2026, 6, 1));
      expect(
        ScheduleGenerator.missedOccurrences(
          schedule: s,
          lastRunAt: d(2026, 1, 1),
          now: d(2026, 1, 15),
        ),
        isEmpty,
      );
    });

    test('end conditions bound the catch-up', () {
      final s = schedule(start: d(2026, 1, 1), maxOccurrences: 5);
      final missed = ScheduleGenerator.missedOccurrences(
        schedule: s,
        lastRunAt: d(2026, 1, 1),
        now: d(2026, 3, 1),
      );
      expect(missed, [
        d(2026, 1, 2),
        d(2026, 1, 3),
        d(2026, 1, 4),
        d(2026, 1, 5),
      ]);
    });

    test('weekly catch-up over two months', () {
      final s = schedule(
        frequency: RecurrenceFrequency.weekly,
        start: d(2026, 9, 7), // a Monday
      );
      final missed = ScheduleGenerator.missedOccurrences(
        schedule: s,
        lastRunAt: d(2026, 9, 7),
        now: d(2026, 11, 2),
      );
      expect(missed.first, d(2026, 9, 14));
      expect(missed.last, d(2026, 11, 2));
      expect(missed, hasLength(8));
      for (final date in missed) {
        expect(date.weekday, DateTime.monday);
      }
    });

    test('time components on inputs are stripped', () {
      final s = schedule(start: DateTime(2026, 1, 1, 15, 30));
      expect(ScheduleGenerator.occurrenceAt(s, 0), d(2026, 1, 1));
      final missed = ScheduleGenerator.missedOccurrences(
        schedule: s,
        lastRunAt: DateTime(2026, 1, 1, 23, 59),
        now: DateTime(2026, 1, 3, 0, 1),
      );
      expect(missed, [d(2026, 1, 2), d(2026, 1, 3)]);
    });
  });

  group('DST transitions', () {
    // All assertions are on calendar dates built with the DateTime(y, m, d)
    // constructor, so they hold in any local timezone; run the suite with
    // TZ=America/New_York to exercise a real DST transition
    // (spring forward 2026-03-08, fall back 2026-11-01).

    test('daily across spring forward: no skip, no duplicate', () {
      final s = schedule(start: d(2026, 3, 5));
      final missed = ScheduleGenerator.missedOccurrences(
        schedule: s,
        lastRunAt: d(2026, 3, 5),
        now: d(2026, 3, 11),
      );
      expect(missed, [
        d(2026, 3, 6),
        d(2026, 3, 7),
        d(2026, 3, 8),
        d(2026, 3, 9),
        d(2026, 3, 10),
        d(2026, 3, 11),
      ]);
    });

    test('daily across fall back: no skip, no duplicate', () {
      final s = schedule(start: d(2026, 10, 29));
      final missed = ScheduleGenerator.missedOccurrences(
        schedule: s,
        lastRunAt: d(2026, 10, 29),
        now: d(2026, 11, 4),
      );
      expect(missed, [
        d(2026, 10, 30),
        d(2026, 10, 31),
        d(2026, 11, 1),
        d(2026, 11, 2),
        d(2026, 11, 3),
        d(2026, 11, 4),
      ]);
    });

    test('weekly anchor weekday holds across a DST change', () {
      // 2026-03-02 is a Monday; the run crosses the 2026-03-08 transition.
      final s = schedule(
        frequency: RecurrenceFrequency.weekly,
        start: d(2026, 3, 2),
      );
      final dates = ScheduleGenerator.occurrencesBetween(
        s,
        from: d(2026, 3, 1),
        to: d(2026, 3, 31),
      );
      expect(dates, [
        d(2026, 3, 2),
        d(2026, 3, 9),
        d(2026, 3, 16),
        d(2026, 3, 23),
        d(2026, 3, 30),
      ]);
      for (final date in dates) {
        expect(date.weekday, DateTime.monday);
      }
    });

    test('monthly across a DST change keeps the anchor day', () {
      final s = schedule(
        frequency: RecurrenceFrequency.monthly,
        start: d(2026, 2, 8),
      );
      expect(
        ScheduleGenerator.occurrencesBetween(
          s,
          from: d(2026, 2, 1),
          to: d(2026, 4, 30),
        ),
        [d(2026, 2, 8), d(2026, 3, 8), d(2026, 4, 8)],
      );
    });
  });
}
