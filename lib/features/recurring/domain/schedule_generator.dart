import 'dart:math' as math;

import 'package:budgetwise/core/database/tables/recurring_rules.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:meta/meta.dart';

/// The immutable schedule parameters of a recurring rule.
///
/// All dates are date-only (local midnight); time-of-day is never
/// significant. [startDate] is the first occurrence. [endDate], when set,
/// is the last allowed occurrence date (inclusive). [maxOccurrences], when
/// set, caps the total number of occurrences counting from [startDate].
/// When both bounds are set, the earlier one wins.
@immutable
class RecurrenceSchedule {
  /// Creates the schedule parameters.
  ///
  /// Callers should pass date-only values (the generator normalizes with
  /// [dateOnly] defensively, so stray time components cannot shift a day).
  const new({
    required this.frequency,
    required this.startDate,
    this.interval = 1,
    this.endDate,
    this.maxOccurrences,
  });

  /// Recurrence unit (daily/weekly/monthly/yearly).
  final RecurrenceFrequency frequency;

  /// Units between occurrences; must be >= 1.
  final int interval;

  /// First occurrence date.
  final DateTime startDate;

  /// Last allowed occurrence date (inclusive); null = no date bound.
  final DateTime? endDate;

  /// Maximum number of occurrences; null = unbounded.
  final int? maxOccurrences;
}

/// Pure schedule math for recurring rules.
///
/// Every function is calendar-based — dates are built with the
/// `DateTime(y, m, d)` constructor, never via [Duration] arithmetic — so a
/// "day" is always exactly one calendar day and sequences neither skip nor
/// duplicate days across daylight-saving transitions.
///
/// Clamping policy: for monthly/yearly schedules the anchor (the start
/// date's day-of-month, or month+day for yearly) is preserved across
/// occurrences; a month that lacks the anchor day clamps to its last day
/// (Jan 31 → Feb 28/29 → Mar 31, never walking forward from the clamped
/// date). Feb 29 yearly rules produce Feb 28 in non-leap years and return
/// to Feb 29 on the next leap year.
class ScheduleGenerator {
  new _();

  /// The 0-based [index]-th occurrence date of [schedule].
  ///
  /// Occurrence 0 is always [RecurrenceSchedule.startDate] (date-only).
  /// Throws [RangeError] when [index] is negative or the schedule's
  /// [RecurrenceSchedule.interval] is < 1, and [ArgumentError] when the
  /// schedule's bounds are inconsistent.
  static DateTime occurrenceAt(RecurrenceSchedule schedule, int index) {
    _validate(schedule);
    RangeError.checkNotNegative(index, 'index');
    final start = dateOnly(schedule.startDate);
    final step = index * schedule.interval;
    switch (schedule.frequency) {
      case RecurrenceFrequency.daily:
        return _addDays(start, step);
      case RecurrenceFrequency.weekly:
        return _addDays(start, step * 7);
      case RecurrenceFrequency.monthly:
        return _addMonths(start, step);
      case RecurrenceFrequency.yearly:
        return _addMonths(start, step * 12);
    }
  }

  /// All occurrence dates of [schedule] in the inclusive range
  /// [from]..[to], oldest first.
  ///
  /// End conditions ([RecurrenceSchedule.endDate] /
  /// [RecurrenceSchedule.maxOccurrences]) are honored. Returns an empty
  /// list when [to] is before [from].
  static List<DateTime> occurrencesBetween(
    RecurrenceSchedule schedule, {
    required DateTime from,
    required DateTime to,
  }) {
    _validate(schedule);
    final start = dateOnly(schedule.startDate);
    final lo = dateOnly(from);
    final hi = dateOnly(to);
    if (hi.isBefore(lo)) return <DateTime>[];
    var index = _firstIndexAtOrAfter(schedule, start, lo);
    final dates = <DateTime>[];
    while (true) {
      final date = occurrenceAt(schedule, index);
      if (date.isAfter(hi) || _isPastEnd(schedule, index, date)) break;
      dates.add(date);
      index++;
    }
    return dates;
  }

  /// The first occurrence date strictly after [after], or null when the
  /// schedule is exhausted by its end conditions.
  static DateTime? nextRunAfter(RecurrenceSchedule schedule, DateTime after) {
    _validate(schedule);
    final start = dateOnly(schedule.startDate);
    final index = _firstIndexAtOrAfter(
      schedule,
      start,
      dayAfter(dateOnly(after)),
    );
    final date = occurrenceAt(schedule, index);
    if (_isPastEnd(schedule, index, date)) return null;
    return date;
  }

  /// All due-but-unprocessed occurrence dates: those with a calendar date
  /// strictly after [lastRunAt]'s date and on or before [now]'s date,
  /// oldest first.
  ///
  /// An occurrence due on [lastRunAt]'s own date is considered already
  /// processed; the engine records [lastRunAt] after each run, which makes
  /// repeated runs idempotent at the date level. End conditions apply.
  /// Returns an empty list when [now] is before the day after [lastRunAt]
  /// or before the schedule's start.
  static List<DateTime> missedOccurrences({
    required RecurrenceSchedule schedule,
    required DateTime lastRunAt,
    required DateTime now,
  }) {
    return occurrencesBetween(
      schedule,
      from: dayAfter(dateOnly(lastRunAt)),
      to: dateOnly(now),
    );
  }

  /// Whether occurrence [index] on [date] falls outside the schedule's end
  /// conditions.
  static bool _isPastEnd(
    RecurrenceSchedule schedule,
    int index,
    DateTime date,
  ) {
    final max = schedule.maxOccurrences;
    if (max != null && index >= max) return true;
    final end = schedule.endDate;
    if (end != null && date.isAfter(dateOnly(end))) return true;
    return false;
  }

  /// Smallest occurrence index whose date is >= [lo].
  ///
  /// Jumps arithmetically to the neighborhood, then steps forward past any
  /// clamped month/year edge, so long gaps (years of missed daily
  /// occurrences) don't iterate one by one.
  static int _firstIndexAtOrAfter(
    RecurrenceSchedule schedule,
    DateTime start,
    DateTime lo,
  ) {
    if (!lo.isAfter(start)) return 0;
    final interval = schedule.interval;
    int index;
    switch (schedule.frequency) {
      case RecurrenceFrequency.daily:
        index = _ceilDiv(_utcDayDiff(lo, start), interval);
      case RecurrenceFrequency.weekly:
        index = _ceilDiv(_utcDayDiff(lo, start), 7 * interval);
      case RecurrenceFrequency.monthly:
        final months = _monthIndex(lo) - _monthIndex(start);
        index = math.max(0, months ~/ interval);
      case RecurrenceFrequency.yearly:
        final years = lo.year - start.year;
        index = math.max(0, years ~/ interval);
    }
    index = math.max(0, index);
    // The arithmetic jump can land up to one clamped edge early (e.g. a
    // month whose anchor day clamped before [lo]'s day); step forward.
    while (occurrenceAt(schedule, index).isBefore(lo)) {
      index++;
    }
    return index;
  }

  static void _validate(RecurrenceSchedule schedule) {
    RangeError.checkValueInInterval(schedule.interval, 1, _maxInt, 'interval');
    final max = schedule.maxOccurrences;
    if (max != null && max < 1) {
      throw ArgumentError.value(max, 'maxOccurrences', 'must be >= 1 when set');
    }
    final end = schedule.endDate;
    if (end != null && dateOnly(end).isBefore(dateOnly(schedule.startDate))) {
      throw ArgumentError.value(end, 'endDate', 'must not be before startDate');
    }
  }

  /// `DateTime(y, m, d + n)`: Dart normalizes day overflow, and because the
  /// constructor builds a local midnight directly, the result is always the
  /// n-th calendar day after [date] — DST transitions cannot shift it.
  static DateTime _addDays(DateTime date, int n) =>
      DateTime(date.year, date.month, date.day + n);

  /// Adds [months] calendar months to [date], clamping the day to the
  /// target month's length. The anchor day is always the day of [date] —
  /// the clamp never walks forward.
  static DateTime _addMonths(DateTime date, int months) {
    final total = date.year * 12 + (date.month - 1) + months;
    final year = total ~/ 12;
    final month = total % 12 + 1;
    final day = math.min(date.day, daysInMonth(year, month));
    return DateTime(year, month, day);
  }

  /// Whole calendar days from [a] to [b], via UTC midnights so a DST
  /// transition between them cannot skew the count.
  static int _utcDayDiff(DateTime b, DateTime a) {
    final ua = DateTime.utc(a.year, a.month, a.day);
    final ub = DateTime.utc(b.year, b.month, b.day);
    return ub.difference(ua).inDays;
  }

  static int _monthIndex(DateTime date) => date.year * 12 + date.month;

  static int _ceilDiv(int n, int d) => n <= 0 ? 0 : (n + d - 1) ~/ d;

  static const int _maxInt = 1 << 62;
}
