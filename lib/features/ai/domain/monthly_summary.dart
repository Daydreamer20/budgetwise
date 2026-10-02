import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/ai/domain/anomaly_detector.dart';
import 'package:meta/meta.dart';

/// Which way the current month's total moved against the baseline mean.
enum SummaryDirection {
  /// Spent more than the baseline mean (beyond the same-band).
  more,

  /// Spent less than the baseline mean (beyond the same-band).
  less,

  /// Within ±[sameBandPercent] of the baseline mean.
  same,

  /// The baseline mean is zero — there is no average to compare against.
  noBaseline,
}

/// Relative band (percent) inside which the month counts as "about the
/// same" as the baseline average, instead of more/less.
const int sameBandPercent = 5;

/// Template-ready data for the monthly summary sentence.
///
/// The widget layer picks the localized template from [direction] and
/// fills the placeholders; all math lives here. Amounts are integer
/// minor units; [changePercent] is an integer percent, half-up.
@immutable
class MonthlySummaryData {
  /// Creates the summary data.
  const new({
    required this.month,
    required this.currencyCode,
    required this.totalMinor,
    required this.averageMinor,
    required this.baselineMonthCount,
    required this.direction,
    required this.changePercent,
  });

  /// The month being summarized (month-start-day aware).
  final DatePeriod month;

  /// ISO 4217 currency code of every amount.
  final String currencyCode;

  /// Total expense this month, minor units.
  final int totalMinor;

  /// Baseline mean monthly expense, minor units (truncated).
  final int averageMinor;

  /// How many observed baseline months the average covers.
  final int baselineMonthCount;

  /// Which template the widget should render.
  final SummaryDirection direction;

  /// |total − average| as an integer percent of the average, half-up.
  /// Only meaningful for [SummaryDirection.more] and
  /// [SummaryDirection.less]; 0 otherwise.
  final int changePercent;
}

/// Builds the monthly-summary data, or null when there are fewer than
/// [minHistoryMonths] observed baseline months — the card then shows the
/// "not enough history" template instead of a comparison.
///
/// [baselineMonthlyTotals] is the total expense per observed baseline
/// month, oldest → newest (summed across categories by the caller).
/// Policy:
/// - A zero baseline mean → [SummaryDirection.noBaseline] (no average
///   to compare against; the first spend is adoption, not a change).
/// - Within ±[sameBandPercent] of the mean → [SummaryDirection.same].
/// - Otherwise more/less with [MonthlySummaryData.changePercent]
///   computed half-up: `(|diff| * 100 + average ~/ 2) ~/ average`.
///
/// Integer math throughout — never a double.
MonthlySummaryData? buildMonthlySummary({
  required DatePeriod month,
  required String currencyCode,
  required List<int> baselineMonthlyTotals,
  required int currentTotalMinor,
  int minHistoryMonths = anomalyMinHistoryMonths,
}) {
  if (baselineMonthlyTotals.length < minHistoryMonths) return null;
  final n = baselineMonthlyTotals.length;
  final sum = baselineMonthlyTotals.fold<int>(0, (a, b) => a + b);
  final average = sum ~/ n;
  if (average == 0) {
    return MonthlySummaryData(
      month: month,
      currencyCode: currencyCode,
      totalMinor: currentTotalMinor,
      averageMinor: 0,
      baselineMonthCount: n,
      direction: SummaryDirection.noBaseline,
      changePercent: 0,
    );
  }
  final diff = currentTotalMinor - average;
  if (diff.abs() * 100 <= average * sameBandPercent) {
    return MonthlySummaryData(
      month: month,
      currencyCode: currencyCode,
      totalMinor: currentTotalMinor,
      averageMinor: average,
      baselineMonthCount: n,
      direction: SummaryDirection.same,
      changePercent: 0,
    );
  }
  final direction = diff > 0 ? SummaryDirection.more : SummaryDirection.less;
  // Half-up integer percent of |diff| over the average.
  final pct = (diff.abs() * 100 + average ~/ 2) ~/ average;
  return MonthlySummaryData(
    month: month,
    currencyCode: currencyCode,
    totalMinor: currentTotalMinor,
    averageMinor: average,
    baselineMonthCount: n,
    direction: direction,
    changePercent: pct,
  );
}
