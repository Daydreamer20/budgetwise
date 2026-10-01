import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:meta/meta.dart';

/// One donut slice: a category's share of the expense total.
///
/// All money stays in integer minor units; [shareBasisPoints] is the
/// slice's share of the total in basis points (0–10000), computed with
/// integer division. The presentation layer converts to `double` only at
/// the fl_chart boundary.
@immutable
class DonutSlice {
  /// Creates the slice.
  const new({
    required this.categoryId,
    required this.categoryName,
    required this.totalMinor,
    required this.shareBasisPoints,
  });

  /// Category id; null for uncategorized spend.
  final String? categoryId;

  /// Category name; null for uncategorized spend (the UI localizes it).
  final String? categoryName;

  /// Spend in minor units (>= 0).
  final int totalMinor;

  /// Share of the view total in basis points; all slices sum to 10000.
  final int shareBasisPoints;
}

/// Pre-aggregated view model for the spending-by-category donut.
@immutable
class DonutView {
  /// Creates the view.
  const new({
    required this.currencyCode,
    required this.slices,
    required this.totalMinor,
  });

  /// ISO 4217 currency code of [totalMinor] and every slice.
  final String currencyCode;

  /// Slices ordered by [DonutSlice.totalMinor] descending.
  final List<DonutSlice> slices;

  /// Sum of all slices in minor units.
  final int totalMinor;

  /// Whether there is anything to draw.
  bool get isEmpty => slices.isEmpty;
}

/// Builds the category donut from [CategoryTotal] aggregates.
///
/// Keeps only [currencyCode] rows with a positive total; shares are
/// integer basis points with the rounding remainder assigned to the
/// largest slice so they always sum to exactly 10000.
DonutView buildDonutView(
  List<CategoryTotal> totals, {
  required String currencyCode,
}) {
  final rows =
      totals
          .where((t) => t.currencyCode == currencyCode && t.totalMinor > 0)
          .toList()
        ..sort((a, b) => b.totalMinor.compareTo(a.totalMinor));
  final total = rows.fold<int>(0, (sum, r) => sum + r.totalMinor);
  if (rows.isEmpty) {
    return DonutView(
      currencyCode: currencyCode,
      slices: const [],
      totalMinor: 0,
    );
  }
  final shares = [for (final r in rows) (r.totalMinor * 10000) ~/ total];
  // Integer division drops the remainder; hand it to the largest slice.
  final remainder = 10000 - shares.fold<int>(0, (sum, s) => sum + s);
  shares[0] += remainder;
  return DonutView(
    currencyCode: currencyCode,
    slices: [
      for (var i = 0; i < rows.length; i++)
        DonutSlice(
          categoryId: rows[i].categoryId,
          categoryName: rows[i].categoryName,
          totalMinor: rows[i].totalMinor,
          shareBasisPoints: shares[i],
        ),
    ],
    totalMinor: total,
  );
}

/// Income and expense totals of one period bucket.
@immutable
class MonthBarBucket {
  /// Creates the bucket.
  const new({
    required this.period,
    required this.incomeMinor,
    required this.expenseMinor,
  });

  /// The bucket's period (a month honoring the month-start day).
  final DatePeriod period;

  /// Income in minor units (>= 0).
  final int incomeMinor;

  /// Expense in minor units (>= 0).
  final int expenseMinor;

  /// Income minus expense; may be negative.
  int get netMinor => incomeMinor - expenseMinor;
}

/// Pre-aggregated view model for the grouped income-vs-expense bar chart.
@immutable
class IncomeExpenseBarsView {
  /// Creates the view.
  const new({required this.currencyCode, required this.buckets});

  /// ISO 4217 currency code of every bucket.
  final String currencyCode;

  /// One bucket per period, oldest → newest.
  final List<MonthBarBucket> buckets;

  /// Whether every bucket is zero.
  bool get isEmpty =>
      buckets.every((b) => b.incomeMinor == 0 && b.expenseMinor == 0);
}

/// Indexes [totals] by calendar day for [currencyCode], summing rows that
/// share a day (the DAO's GROUP BY yields unique days; summing keeps the
/// mapping total rather than silently dropping duplicates).
Map<DateTime, int> _sumByDay(List<DayTotal> totals, String currencyCode) {
  final byDay = <DateTime, int>{};
  for (final t in totals) {
    if (t.currencyCode != currencyCode) continue;
    byDay.update(
      dateOnly(t.day),
      (value) => value + t.totalMinor,
      ifAbsent: () => t.totalMinor,
    );
  }
  return byDay;
}

/// Builds the per-period income-vs-expense bars from [DayTotal] aggregates.
///
/// Days are bucketed into [months] with calendar math from
/// `core/utils/periods.dart` — the DAO already aggregated per day, so this
/// is regrouping, not new math. Only [currencyCode] rows count.
IncomeExpenseBarsView buildIncomeExpenseBars({
  required List<DayTotal> incomeByDay,
  required List<DayTotal> expenseByDay,
  required List<DatePeriod> months,
  required String currencyCode,
}) {
  final income = _sumByDay(incomeByDay, currencyCode);
  final expense = _sumByDay(expenseByDay, currencyCode);
  return IncomeExpenseBarsView(
    currencyCode: currencyCode,
    buckets: [
      for (final month in months)
        MonthBarBucket(
          period: month,
          incomeMinor: _sumDays(income, month),
          expenseMinor: _sumDays(expense, month),
        ),
    ],
  );
}

/// Sums the per-day [totals] over every day of [period].
int _sumDays(Map<DateTime, int> totals, DatePeriod period) {
  var sum = 0;
  var day = period.start;
  for (var i = 0; i < period.dayCount; i++) {
    sum += totals[day] ?? 0;
    day = dayAfter(day);
  }
  return sum;
}

/// Spend of one calendar day.
@immutable
class DailySpendPoint {
  /// Creates the point.
  const new({required this.date, required this.spendMinor});

  /// The calendar day (local midnight).
  final DateTime date;

  /// Spend in minor units (>= 0); zero when nothing was spent.
  final int spendMinor;
}

/// Pre-aggregated view model for the daily-spend line chart.
@immutable
class DailySpendView {
  /// Creates the view.
  const new({required this.currencyCode, required this.points});

  /// ISO 4217 currency code of every point.
  final String currencyCode;

  /// One point per day of the period, ascending; zero-filled.
  final List<DailySpendPoint> points;

  /// Whether every day is zero.
  bool get isEmpty => points.every((p) => p.spendMinor == 0);
}

/// Builds the daily-spend series from [DayTotal] expense aggregates.
///
/// Every day of [period] gets a point — days the DAO did not return
/// (no spend) become zero points. Only [currencyCode] rows count.
DailySpendView buildDailySpendView({
  required List<DayTotal> expenseByDay,
  required DatePeriod period,
  required String currencyCode,
}) {
  final byDay = _sumByDay(expenseByDay, currencyCode);
  final points = <DailySpendPoint>[];
  var day = period.start;
  for (var i = 0; i < period.dayCount; i++) {
    points.add(DailySpendPoint(date: day, spendMinor: byDay[day] ?? 0));
    day = dayAfter(day);
  }
  return DailySpendView(currencyCode: currencyCode, points: points);
}

/// Cumulative spend at the end of one calendar day.
@immutable
class BudgetOverlayPoint {
  /// Creates the point.
  const new({required this.date, required this.cumulativeSpendMinor});

  /// The calendar day (local midnight).
  final DateTime date;

  /// Cumulative spend since the period start, in minor units (>= 0).
  final int cumulativeSpendMinor;
}

/// Pre-aggregated view model for the cumulative-spend-vs-budget overlay.
///
/// [budgetLineMinor] is the effective budget (nominal amount plus any
/// rollover carry-in, supplied by the caller from the budget's progress
/// math); the presentation layer draws it as a flat reference line.
@immutable
class BudgetOverlayView {
  /// Creates the view.
  const new({
    required this.budgetId,
    required this.budgetName,
    required this.currencyCode,
    required this.period,
    required this.points,
    required this.budgetLineMinor,
  });

  /// The budget this overlay is for.
  final String budgetId;

  /// Budget display name; null means unnamed.
  final String? budgetName;

  /// ISO 4217 currency code of the budget and every point.
  final String currencyCode;

  /// The budget's canonical period.
  final DatePeriod period;

  /// Cumulative spend per day, ascending; one point per period day.
  final List<BudgetOverlayPoint> points;

  /// The flat budget reference line, in minor units (>= 0).
  final int budgetLineMinor;

  /// Total spent in the period (the last cumulative point).
  int get spentTotalMinor =>
      points.isEmpty ? 0 : points.last.cumulativeSpendMinor;

  /// Whether the cumulative spend exceeds the budget line.
  bool get overBudget => spentTotalMinor > budgetLineMinor;
}

/// Builds the cumulative-spend-vs-budget overlay from [DayTotal] expense
/// aggregates and the budget's effective amount.
///
/// Only [currencyCode] rows count — budget spend excludes other
/// currencies (no FX source), matching the budgets feature's semantics.
BudgetOverlayView buildBudgetOverlay({
  required String budgetId,
  required String? budgetName,
  required String currencyCode,
  required DatePeriod period,
  required int budgetEffectiveMinor,
  required List<DayTotal> expenseByDay,
}) {
  final byDay = _sumByDay(expenseByDay, currencyCode);
  final points = <BudgetOverlayPoint>[];
  var cumulative = 0;
  var day = period.start;
  for (var i = 0; i < period.dayCount; i++) {
    cumulative += byDay[day] ?? 0;
    points.add(BudgetOverlayPoint(date: day, cumulativeSpendMinor: cumulative));
    day = dayAfter(day);
  }
  return BudgetOverlayView(
    budgetId: budgetId,
    budgetName: budgetName,
    currencyCode: currencyCode,
    period: period,
    points: points,
    budgetLineMinor: budgetEffectiveMinor,
  );
}
