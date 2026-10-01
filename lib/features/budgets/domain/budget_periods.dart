import 'package:budgetwise/core/database/tables/budgets.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:meta/meta.dart';

/// The period a budget instance covers.
///
/// Pure calendar math; the only date knowledge budgets need. The Phase 2
/// progress calculator builds on this.
///
/// - [BudgetPeriodType.monthly]: the monthly period containing
///   [anchorStartDate], with months starting on [monthStartDay].
/// - [BudgetPeriodType.weekly]: the 7-day window starting on the calendar
///   date of [anchorStartDate] (anchored weeks, not Monday-snapped — the
///   budget's own start day defines the rhythm).
/// - [BudgetPeriodType.custom]: the explicit
///   [anchorStartDate]..[customEndDate] range (also the form one-time
///   budgets take); [customEndDate] is required.
///
/// Throws [ArgumentError] when [monthStartDay] is outside 1–31, or when a
/// custom budget has no [customEndDate].
@immutable
class BudgetPeriodInput {
  /// Creates the input.
  const new({
    required this.periodType,
    required this.anchorStartDate,
    this.customEndDate,
    this.monthStartDay = 1,
  });

  /// Monthly, weekly, or custom.
  final BudgetPeriodType periodType;

  /// Anchor date for monthly/weekly, start of the range for custom.
  final DateTime anchorStartDate;

  /// End of a custom range (inclusive); required for custom budgets.
  final DateTime? customEndDate;

  /// Month-start day for monthly budgets (1–31).
  final int monthStartDay;
}

/// Returns the calendar period a budget with [input] covers.
DatePeriod budgetPeriod(BudgetPeriodInput input) {
  RangeError.checkValueInInterval(input.monthStartDay, 1, 31, 'monthStartDay');
  switch (input.periodType) {
    case BudgetPeriodType.monthly:
      return monthlyPeriod(
        input.anchorStartDate,
        monthStartDay: input.monthStartDay,
      );
    case BudgetPeriodType.weekly:
      final start = dateOnly(input.anchorStartDate);
      return DatePeriod(
        start: start,
        end: DateTime(start.year, start.month, start.day + 6),
      );
    case BudgetPeriodType.custom:
      final end = input.customEndDate;
      if (end == null) {
        throw ArgumentError.value(
          input.customEndDate,
          'customEndDate',
          'customEndDate is required for custom budgets',
        );
      }
      return customPeriod(input.anchorStartDate, end);
  }
}

/// Returns the period immediately before a budget's current period.
///
/// Used by period history: walking backwards from the anchor with
/// [budgetPeriod]/[previousBudgetPeriod]. Monthly steps back one
/// month-start-day month, weekly steps back exactly 7 days (preserving the
/// anchor rhythm), custom steps back by its own day count.
DatePeriod previousBudgetPeriod(BudgetPeriodInput input) {
  final current = budgetPeriod(input);
  switch (input.periodType) {
    case BudgetPeriodType.monthly:
      return previousMonthlyPeriod(current, monthStartDay: input.monthStartDay);
    case BudgetPeriodType.weekly:
      final end = dayBefore(current.start);
      return DatePeriod(
        start: DateTime(end.year, end.month, end.day - 6),
        end: end,
      );
    case BudgetPeriodType.custom:
      final end = dayBefore(current.start);
      return DatePeriod(
        start: DateTime(end.year, end.month, end.day - current.dayCount + 1),
        end: end,
      );
  }
}

/// Returns the period immediately following a budget's current period.
///
/// Used by copy-last-period: the copy's anchor becomes the next period's
/// start (and its end for custom ranges). Monthly advances by whole
/// month-start-day months, weekly by 7 days, custom by the same day count
/// shifted past the current end.
DatePeriod nextBudgetPeriod(BudgetPeriodInput input) {
  final current = budgetPeriod(input);
  switch (input.periodType) {
    case BudgetPeriodType.monthly:
      return nextMonthlyPeriod(current, monthStartDay: input.monthStartDay);
    case BudgetPeriodType.weekly:
      final start = dayAfter(current.end);
      return DatePeriod(
        start: start,
        end: DateTime(start.year, start.month, start.day + 6),
      );
    case BudgetPeriodType.custom:
      final start = dayAfter(current.end);
      final dayCount = current.dayCount;
      return DatePeriod(
        start: start,
        end: DateTime(start.year, start.month, start.day + dayCount - 1),
      );
  }
}
