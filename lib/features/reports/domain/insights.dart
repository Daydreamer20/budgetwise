import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:meta/meta.dart';

/// Average daily spend over [period] in minor units of [currencyCode],
/// from [expenseByDay] expense aggregates.
///
/// The expense total is divided by the period's day count with exact
/// integer math, rounded half-up. Only [currencyCode] rows count —
/// currencies are never converted. Returns 0 for a degenerate
/// (zero-day) period; [DatePeriod.dayCount] is always >= 1 for valid
/// periods, so the guard is defensive.
int averageDailySpend({
  required List<DayTotal> expenseByDay,
  required DatePeriod period,
  required String currencyCode,
}) {
  final days = period.dayCount;
  if (days <= 0) return 0;
  final total = expenseByDay
      .where((d) => d.currencyCode == currencyCode)
      .fold<int>(0, (sum, d) => sum + d.totalMinor);
  // Half-up on non-negative operands: (2*n + d) ~/ (2*d).
  return (2 * total + days) ~/ (2 * days);
}

/// The category with the highest expense total in [currencyCode], or
/// null when no row matches.
///
/// Ties resolve to the first row in [expenseByCategory] order — the DAO
/// orders by total descending then category name ascending, so ties are
/// effectively alphabetical.
CategoryTotal? topCategoryBySpend({
  required List<CategoryTotal> expenseByCategory,
  required String currencyCode,
}) {
  CategoryTotal? best;
  for (final row in expenseByCategory) {
    if (row.currencyCode != currencyCode) continue;
    if (best == null || row.totalMinor > best.totalMinor) best = row;
  }
  return best;
}

/// The day with the highest expense total in [currencyCode], or null
/// when no row matches.
///
/// Ties resolve to the earliest day — the DAO orders days ascending, so
/// the first-seen row wins.
DayTotal? busiestDay({
  required List<DayTotal> expenseByDay,
  required String currencyCode,
}) {
  DayTotal? best;
  for (final row in expenseByDay) {
    if (row.currencyCode != currencyCode) continue;
    if (best == null || row.totalMinor > best.totalMinor) best = row;
  }
  return best;
}

/// Pre-aggregated view model for the reports insights strip.
///
/// All money is integer minor units of [currencyCode]; no conversion,
/// no doubles. The widget layer only formats and lays out.
@immutable
class InsightsView {
  /// Creates the view.
  const new({
    required this.currencyCode,
    required this.period,
    required this.averageDailySpendMinor,
    required this.biggestExpense,
    required this.topCategory,
    required this.busiestDay,
  });

  /// ISO 4217 currency code of every amount.
  final String currencyCode;

  /// The report window the insights were computed over.
  final DatePeriod period;

  /// Mean expense per day of [period], half-up, in minor units.
  final int averageDailySpendMinor;

  /// The single largest expense row in the window; null when there is
  /// no spend (the DAO scopes this to [currencyCode] already, so it is
  /// passed through untouched).
  final LargestTransaction? biggestExpense;

  /// Highest-spending category; null when there is no spend.
  final CategoryTotal? topCategory;

  /// Highest-spending day; null when there is no spend.
  final DayTotal? busiestDay;

  /// Whether the window has any spend at all.
  bool get isEmpty => biggestExpense == null;
}

/// Builds the insights strip view model from pre-aggregated DAO data.
///
/// [expenseByCategory] and [expenseByDay] are expense-only aggregates
/// (the DAO excludes transfers unless asked); [biggestExpense] is the
/// DAO's single largest matching row, already scoped to [currencyCode].
/// Every figure is computed from these inputs — no widget does math.
InsightsView buildInsightsView({
  required List<CategoryTotal> expenseByCategory,
  required List<DayTotal> expenseByDay,
  required LargestTransaction? biggestExpense,
  required DatePeriod period,
  required String currencyCode,
}) => InsightsView(
  currencyCode: currencyCode,
  period: period,
  averageDailySpendMinor: averageDailySpend(
    expenseByDay: expenseByDay,
    period: period,
    currencyCode: currencyCode,
  ),
  biggestExpense: biggestExpense,
  topCategory: topCategoryBySpend(
    expenseByCategory: expenseByCategory,
    currencyCode: currencyCode,
  ),
  busiestDay: busiestDay(
    expenseByDay: expenseByDay,
    currencyCode: currencyCode,
  ),
);
