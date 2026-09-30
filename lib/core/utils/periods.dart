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

/// The calendar day after [date] (DST-safe: no [Duration] arithmetic).
DateTime _dayAfter(DateTime date) =>
    DateTime(date.year, date.month, date.day + 1);

/// The calendar day before [date] (DST-safe: no [Duration] arithmetic).
DateTime dayBefore(DateTime date) => _dayBefore(date);

/// The calendar day before [date] (DST-safe: no [Duration] arithmetic).
DateTime _dayBefore(DateTime date) =>
    DateTime(date.year, date.month, date.day - 1);
