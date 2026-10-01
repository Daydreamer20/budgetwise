import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/reports/domain/report_view_models.dart';
import 'package:meta/meta.dart';

/// Net savings rate of one income/expense pair, in basis points of income
/// (10000 = 100%): `(income − expense) / income`, computed with exact
/// integer arithmetic — never double.
///
/// Returns null when [incomeMinor] is zero but [expenseMinor] is not:
/// a rate over zero income is undefined (no division by zero). When both
/// are zero there is no money movement at all and the rate reads 0% —
/// the same degenerate convention as `percentChangeBasisPoints`
/// (`period_comparison.dart`). Rounding is half away from zero, matching
/// that function's convention for signed results.
int? savingsRateBasisPoints(int incomeMinor, int expenseMinor) {
  if (incomeMinor == 0) {
    return expenseMinor == 0 ? 0 : null;
  }
  final netMinor = incomeMinor - expenseMinor;
  final scaled = netMinor * 10000;
  final rounded =
      (2 * scaled.abs() + incomeMinor.abs()) ~/ (2 * incomeMinor.abs());
  return scaled >= 0 ? rounded : -rounded;
}

/// One month's net savings rate.
@immutable
class SavingsRateMonth {
  /// Creates the row.
  const new({required this.period, required this.rateBasisPoints});

  /// The month this rate covers (a month-start-day-anchored month, the
  /// same bucket shape the income-vs-expense bar chart draws).
  final DatePeriod period;

  /// Net savings rate in basis points (10000 = 100%), or null when the
  /// month had zero income but nonzero expense (undefined — see
  /// [savingsRateBasisPoints]).
  final int? rateBasisPoints;
}

/// Pre-aggregated view model for the net-savings-rate card.
///
/// All money stays in integer minor units; rates are basis points of
/// income (see [savingsRateBasisPoints]). The widget layer only formats
/// and lays out — no chart or widget computes its own math (the Phase 3
/// acceptance criterion).
@immutable
class SavingsRateView {
  /// Creates the view.
  const new({
    required this.currencyCode,
    required this.months,
    required this.overallBasisPoints,
    required this.isEmpty,
  });

  /// ISO 4217 currency code of the underlying aggregates.
  final String currencyCode;

  /// One row per month bucket, oldest → newest.
  final List<SavingsRateMonth> months;

  /// Income-weighted rate over the whole window: (Σincome − Σexpense) /
  /// Σincome — not the mean of the monthly rates, so a big month counts
  /// more than a quiet one. Null when the window's total income is zero
  /// but its total expense is not (undefined).
  final int? overallBasisPoints;

  /// Whether the window had no income and no expense at all.
  final bool isEmpty;
}

/// Builds the savings-rate view from per-month income/expense buckets.
///
/// The buckets come from [buildIncomeExpenseBars] — the same
/// month-start-day-anchored buckets the income-vs-expense bar chart
/// draws — so the two cards always agree on the months and the totals.
/// They are already filtered to one currency by their own builder; the
/// rate is computed per currency, never converted.
SavingsRateView buildSavingsRateView({
  required List<MonthBarBucket> buckets,
  required String currencyCode,
}) {
  var incomeMinor = 0;
  var expenseMinor = 0;
  final months = <SavingsRateMonth>[];
  for (final bucket in buckets) {
    incomeMinor += bucket.incomeMinor;
    expenseMinor += bucket.expenseMinor;
    months.add(
      SavingsRateMonth(
        period: bucket.period,
        rateBasisPoints: savingsRateBasisPoints(
          bucket.incomeMinor,
          bucket.expenseMinor,
        ),
      ),
    );
  }
  return SavingsRateView(
    currencyCode: currencyCode,
    months: months,
    overallBasisPoints: savingsRateBasisPoints(incomeMinor, expenseMinor),
    isEmpty: incomeMinor == 0 && expenseMinor == 0,
  );
}
