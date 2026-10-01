import 'package:budgetwise/core/utils/periods.dart';
import 'package:meta/meta.dart';

/// Preset ranges offered by the shared report period picker.
enum ReportPeriodPreset {
  /// The current month-start-day month.
  thisMonth,

  /// The previous month-start-day month.
  lastMonth,

  /// The current plus the two previous month-start-day months.
  last3Months,

  /// The current plus the five previous month-start-day months.
  last6Months,

  /// January 1 of this year through today (calendar-year based; the
  /// month-start day does not apply).
  yearToDate,

  /// The previous calendar year.
  lastYear,

  /// No date restriction.
  allTime,

  /// An explicit custom range ([ReportPeriodSelection.customStart] to
  /// [ReportPeriodSelection.customEnd]).
  custom,
}

/// How the comparison window is derived from the selected window.
enum ReportComparisonMode {
  /// The equal-length window immediately before the selected window:
  /// month-over-month for month presets, custom-vs-previous for custom
  /// ranges (see [previousEqualPeriod]).
  monthOverMonth,

  /// The selected window shifted back one calendar year
  /// (see [samePeriodLastYear]).
  yearOverYear,
}

/// A period picker's selection: a preset plus explicit dates for
/// [ReportPeriodPreset.custom].
@immutable
class ReportPeriodSelection {
  /// Creates a selection.
  const new({required this.preset, this.customStart, this.customEnd});

  /// The chosen preset.
  final ReportPeriodPreset preset;

  /// Custom range start (date-only); set when [preset] is
  /// [ReportPeriodPreset.custom].
  final DateTime? customStart;

  /// Custom range end (date-only); set when [preset] is
  /// [ReportPeriodPreset.custom].
  final DateTime? customEnd;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReportPeriodSelection &&
          other.preset == preset &&
          other.customStart == customStart &&
          other.customEnd == customEnd;

  @override
  int get hashCode => Object.hash(preset, customStart, customEnd);

  @override
  String toString() =>
      'ReportPeriodSelection($preset, $customStart..$customEnd)';
}

/// The default selection: the last 6 month-start-day months, matching the
/// window the reports screen showed before the picker existed.
const ReportPeriodSelection defaultReportPeriodSelection =
    ReportPeriodSelection(preset: ReportPeriodPreset.last6Months);

/// The last [months] month-start-day months ending with the one containing
/// [today], as a single window.
///
/// Used to bound the [ReportPeriodPreset.allTime] preset for charts that
/// need a finite domain (bar buckets, the daily line, the net-worth
/// trend); the donut and the currency list still aggregate all time.
DatePeriod trailingMonthsPeriod(
  DateTime today,
  int months, {
  required int monthStartDay,
}) {
  RangeError.checkValueInInterval(months, 1, 1200, 'months');
  final last = monthlyPeriod(dateOnly(today), monthStartDay: monthStartDay);
  var first = last;
  for (var i = 1; i < months; i++) {
    first = previousMonthlyPeriod(first, monthStartDay: monthStartDay);
  }
  return DatePeriod(start: first.start, end: last.end);
}

/// Resolves [selection] to a concrete window; null means all time (no
/// date restriction).
///
/// Pure: [today] and [monthStartDay] are injected so the resolution is
/// unit-testable. Month-based presets honor the month-start day;
/// [ReportPeriodPreset.yearToDate] and [ReportPeriodPreset.lastYear] are
/// calendar-year based. Throws [StateError] when the custom preset has
/// no dates, [ArgumentError] when the custom start is after the end.
DatePeriod? resolveReportPeriod(
  ReportPeriodSelection selection, {
  required DateTime today,
  required int monthStartDay,
}) {
  final now = dateOnly(today);
  switch (selection.preset) {
    case ReportPeriodPreset.thisMonth:
      return monthlyPeriod(now, monthStartDay: monthStartDay);
    case ReportPeriodPreset.lastMonth:
      return previousMonthlyPeriod(
        monthlyPeriod(now, monthStartDay: monthStartDay),
        monthStartDay: monthStartDay,
      );
    case ReportPeriodPreset.last3Months:
      return trailingMonthsPeriod(now, 3, monthStartDay: monthStartDay);
    case ReportPeriodPreset.last6Months:
      return trailingMonthsPeriod(now, 6, monthStartDay: monthStartDay);
    case ReportPeriodPreset.yearToDate:
      return customPeriod(DateTime(now.year), now);
    case ReportPeriodPreset.lastYear:
      return DatePeriod(
        start: DateTime(now.year - 1),
        end: DateTime(now.year - 1, 12, 31),
      );
    case ReportPeriodPreset.allTime:
      return null;
    case ReportPeriodPreset.custom:
      final start = selection.customStart;
      final end = selection.customEnd;
      if (start == null || end == null) {
        throw StateError('custom preset requires customStart and customEnd');
      }
      return customPeriod(start, end);
  }
}
