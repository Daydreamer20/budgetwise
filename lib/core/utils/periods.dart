import 'dart:math' as math;

import 'package:meta/meta.dart';

/// A closed range of calendar dates, [start] and [end] inclusive.
///
/// Both are local midnights; time-of-day is never significant. All
/// arithmetic in this library is calendar-based (never [Duration]), so
/// results are stable across daylight-saving transitions.
@immutable
class DatePeriod {
  /// Creates a period from [start] to [end] (both inclusive).
  ///
  /// Callers must pass date-only values with `start <= end`; the
  /// constructors in this library always do.
  const new({required this.start, required this.end});

  /// First day of the period (local midnight).
  final DateTime start;

  /// Last day of the period (local midnight).
  final DateTime end;

  /// Whether [date] falls inside the period (time-of-day ignored).
  bool contains(DateTime date) {
    final d = _dateOnly(date);
    return !d.isBefore(start) && !d.isAfter(end);
  }

  /// Number of calendar days in the period, inclusive.
  ///
  /// Computed via UTC midnights so DST transitions cannot skew the count.
  int get dayCount {
    final a = DateTime.utc(start.year, start.month, start.day);
    final b = DateTime.utc(end.year, end.month, end.day);
    return b.difference(a).inDays + 1;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DatePeriod && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => '${_iso(start)}..${_iso(end)}';

  static String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}

/// The monthly period containing [date], where months start on
/// [monthStartDay] (1–31).
///
/// A start day beyond a month's length clamps to that month's last day
/// (e.g. 31 → Feb 28/29). For example, with `monthStartDay: 25`,
/// 2024-01-10 falls in 2023-12-25..2024-01-24.
DatePeriod monthlyPeriod(DateTime date, {int monthStartDay = 1}) {
  RangeError.checkValueInInterval(monthStartDay, 1, 31, 'monthStartDay');
  final d = _dateOnly(date);
  final thisStart = _monthlyStart(d.year, d.month, monthStartDay);
  if (!d.isBefore(thisStart)) {
    final nextStart = _monthlyStart(d.year, d.month + 1, monthStartDay);
    return DatePeriod(start: thisStart, end: _dayBefore(nextStart));
  }
  final prevStart = _monthlyStart(d.year, d.month - 1, monthStartDay);
  return DatePeriod(start: prevStart, end: _dayBefore(thisStart));
}

/// The period after [period] for the same [monthStartDay].
DatePeriod nextMonthlyPeriod(DatePeriod period, {int monthStartDay = 1}) =>
    monthlyPeriod(_dayAfter(period.end), monthStartDay: monthStartDay);

/// The period before [period] for the same [monthStartDay].
DatePeriod previousMonthlyPeriod(DatePeriod period, {int monthStartDay = 1}) =>
    monthlyPeriod(_dayBefore(period.start), monthStartDay: monthStartDay);

/// The weekly period containing [date]; weeks start on [weekStart]
/// ([DateTime.monday] by default, 1–7).
DatePeriod weeklyPeriod(DateTime date, {int weekStart = DateTime.monday}) {
  RangeError.checkValueInInterval(weekStart, 1, 7, 'weekStart');
  final d = _dateOnly(date);
  final offset = (d.weekday - weekStart) % 7;
  final start = DateTime(d.year, d.month, d.day - offset);
  return DatePeriod(
    start: start,
    end: DateTime(start.year, start.month, start.day + 6),
  );
}

/// The week after [period] for the same [weekStart].
DatePeriod nextWeeklyPeriod(
  DatePeriod period, {
  int weekStart = DateTime.monday,
}) => weeklyPeriod(_dayAfter(period.end), weekStart: weekStart);

/// The week before [period] for the same [weekStart].
DatePeriod previousWeeklyPeriod(
  DatePeriod period, {
  int weekStart = DateTime.monday,
}) => weeklyPeriod(_dayBefore(period.start), weekStart: weekStart);

/// A custom period from [start] to [end] (both inclusive, time stripped).
///
/// Throws [ArgumentError] when [start] is after [end].
DatePeriod customPeriod(DateTime start, DateTime end) {
  final s = _dateOnly(start);
  final e = _dateOnly(end);
  if (s.isAfter(e)) {
    throw ArgumentError('custom period start must not be after end');
  }
  return DatePeriod(start: s, end: e);
}

/// Number of days in [month] of [year].
int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

/// Strips the time-of-day, keeping the calendar date.
DateTime dateOnly(DateTime date) => _dateOnly(date);

/// Strips the time-of-day, keeping the calendar date.
DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

/// Start of the month-start-day period in ([year], [month]).
DateTime _monthlyStart(int year, int month, int monthStartDay) {
  final base = DateTime(year, month);
  final day = math.min(monthStartDay, daysInMonth(base.year, base.month));
  return DateTime(base.year, base.month, day);
}

/// The calendar day after [date] (DST-safe: no [Duration] arithmetic).
DateTime dayAfter(DateTime date) => _dayAfter(date);

/// Adds [days] calendar days to [date] (DST-safe: no [Duration]
/// arithmetic).
///
/// The result is date-only. Negative [days] moves backwards in time.
DateTime addDays(DateTime date, int days) {
  final d = dateOnly(date);
  return DateTime(d.year, d.month, d.day + days);
}

/// The calendar day after [date] (DST-safe: no [Duration] arithmetic).
DateTime _dayAfter(DateTime date) =>
    DateTime(date.year, date.month, date.day + 1);

/// The calendar day before [date] (DST-safe: no [Duration] arithmetic).
DateTime dayBefore(DateTime date) => _dayBefore(date);

/// The calendar day before [date] (DST-safe: no [Duration] arithmetic).
DateTime _dayBefore(DateTime date) =>
    DateTime(date.year, date.month, date.day - 1);

/// The month-start-day-aware monthly periods covering [period], oldest →
/// newest.
///
/// The first period is the one containing the start of [period], the last
/// the one containing the end of [period].
List<DatePeriod> monthlyPeriodsCovering(
  DatePeriod period, {
  int monthStartDay = 1,
}) {
  final months = <DatePeriod>[];
  var current = monthlyPeriod(period.start, monthStartDay: monthStartDay);
  final last = monthlyPeriod(period.end, monthStartDay: monthStartDay);
  while (!current.start.isAfter(last.start)) {
    months.add(current);
    current = nextMonthlyPeriod(current, monthStartDay: monthStartDay);
  }
  return months;
}

/// The window immediately before [period], with the same shape.
///
/// When [period] exactly covers whole month-start-day months (e.g. the
/// "last 3 months" preset), the result covers the same number of whole
/// months, ending the day before [period] starts. Otherwise (custom
/// ranges) it is the equal-length day range ending the day before
/// [period] starts.
DatePeriod previousEqualPeriod(DatePeriod period, {int monthStartDay = 1}) {
  final firstMonth = monthlyPeriod(period.start, monthStartDay: monthStartDay);
  final lastMonth = monthlyPeriod(period.end, monthStartDay: monthStartDay);
  if (firstMonth.start == period.start && lastMonth.end == period.end) {
    var count = 0;
    var cursor = firstMonth;
    while (!cursor.start.isAfter(lastMonth.start)) {
      count++;
      cursor = nextMonthlyPeriod(cursor, monthStartDay: monthStartDay);
    }
    var start = firstMonth;
    for (var i = 0; i < count; i++) {
      start = previousMonthlyPeriod(start, monthStartDay: monthStartDay);
    }
    return DatePeriod(start: start.start, end: dayBefore(period.start));
  }
  final end = dayBefore(period.start);
  final start = DateTime(end.year, end.month, end.day - (period.dayCount - 1));
  return DatePeriod(start: start, end: end);
}

/// [period] shifted back one calendar year, preserving month-start-day
/// alignment.
///
/// Whole-month windows shift by whole months (the same month-start-day
/// months a year earlier); custom ranges shift calendar dates with the
/// day clamped to the target month (Feb 29 → Feb 28).
DatePeriod samePeriodLastYear(DatePeriod period, {int monthStartDay = 1}) {
  final firstMonth = monthlyPeriod(period.start, monthStartDay: monthStartDay);
  final lastMonth = monthlyPeriod(period.end, monthStartDay: monthStartDay);
  if (firstMonth.start == period.start && lastMonth.end == period.end) {
    // Step back whole months (twelve of them) rather than shifting
    // calendar dates: clamped month-start days (e.g. the 31st in
    // February) would otherwise land the shifted end date in a different
    // month than the shifted start.
    DatePeriod stepBackAYear(DatePeriod p) {
      var shifted = p;
      for (var i = 0; i < 12; i++) {
        shifted = previousMonthlyPeriod(shifted, monthStartDay: monthStartDay);
      }
      return shifted;
    }

    final shiftedFirst = stepBackAYear(firstMonth);
    final shiftedLast = stepBackAYear(lastMonth);
    return DatePeriod(start: shiftedFirst.start, end: shiftedLast.end);
  }
  DateTime shift(DateTime d) => DateTime(
    d.year - 1,
    d.month,
    math.min(d.day, daysInMonth(d.year - 1, d.month)),
  );
  return DatePeriod(start: shift(period.start), end: shift(period.end));
}
