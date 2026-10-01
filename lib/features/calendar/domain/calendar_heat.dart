import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:meta/meta.dart';

/// Number of heat buckets above zero; bucket indices run 0..[maxHeatBucket].
///
/// Five levels total (0 = no heat) give enough visual gradation for a
/// month of daily totals without implying false precision.
const int maxHeatBucket = 4;

/// The heat bucket for a day's expense [totalMinor], normalized against
/// the month's busiest day [maxTotalMinor].
///
/// Exact integer math throughout: `(total * maxHeatBucket) ~/ max`, so a
/// day that spent the most reads [maxHeatBucket] and a zero day reads 0.
/// When [maxTotalMinor] is zero (an empty month) every day reads 0 — no
/// division by zero, ever. Negative inputs are clamped to 0 defensively
/// (DAO totals are never negative).
int heatBucket({required int totalMinor, required int maxTotalMinor}) {
  if (totalMinor <= 0 || maxTotalMinor <= 0) return 0;
  final bucket = (totalMinor * maxHeatBucket) ~/ maxTotalMinor;
  return bucket.clamp(0, maxHeatBucket);
}

/// The alpha channel (0–255) for a heat [bucket], on the theme's heat
/// color.
///
/// Pure integer math: `bucket * 255 ~/ maxHeatBucket` — no doubles at any
/// point, not even at the color boundary, because the alpha channel is
/// an integer 0–255.
int heatAlpha(int bucket) =>
    (bucket.clamp(0, maxHeatBucket) * 255) ~/ maxHeatBucket;

/// One calendar day in the month view.
///
/// Heat is driven by expense spend only (the calendar is a *spending*
/// heatmap); income and transfer activity shows as dots, never heat.
@immutable
class CalendarDay {
  /// Creates one day of the calendar month view.
  const new({
    required this.day,
    required this.expenseMinor,
    required this.expenseCount,
    required this.incomeCount,
    required this.transferCount,
  });

  /// The calendar day (local midnight).
  final DateTime day;

  /// Expense total in minor units of the view's currency.
  final int expenseMinor;

  /// Number of expense transactions (drives the expense dot).
  final int expenseCount;

  /// Number of income transactions (drives the income dot).
  final int incomeCount;

  /// Number of transfer transactions (drives the transfer dot).
  final int transferCount;

  /// Whether any transaction landed on this day.
  bool get hasTransactions =>
      expenseCount > 0 || incomeCount > 0 || transferCount > 0;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CalendarDay &&
          other.day == day &&
          other.expenseMinor == expenseMinor &&
          other.expenseCount == expenseCount &&
          other.incomeCount == incomeCount &&
          other.transferCount == transferCount;

  @override
  int get hashCode =>
      Object.hash(day, expenseMinor, expenseCount, incomeCount, transferCount);

  @override
  String toString() =>
      'CalendarDay($day, expense=$expenseMinor×$expenseCount, '
      'income×$incomeCount, transfer×$transferCount)';
}

/// The pre-aggregated month view the calendar screen renders.
///
/// One [CalendarDay] per day of [month] (anchored month-start-day period),
/// zero-filled; [maxExpenseMinor] is the normalization denominator for
/// [heatBucket].
@immutable
class CalendarMonthView {
  /// Creates a calendar month view.
  const new({
    required this.month,
    required this.currencyCode,
    required this.days,
    required this.maxExpenseMinor,
  });

  /// The anchored month the grid covers.
  final DatePeriod month;

  /// ISO 4217 currency the heat and totals are expressed in.
  final String currencyCode;

  /// One entry per day of [month], ordered oldest → newest.
  final List<CalendarDay> days;

  /// The largest single-day expense total in the month (minor units);
  /// 0 for an empty month.
  final int maxExpenseMinor;

  /// Whether any day in the month has a transaction.
  bool get hasTransactions => days.any((d) => d.hasTransactions);

  /// The heat bucket for [day]'s expense total.
  int heatBucketFor(CalendarDay day) =>
      heatBucket(totalMinor: day.expenseMinor, maxTotalMinor: maxExpenseMinor);
}

/// Builds the calendar month view from per-day, per-type aggregates.
///
/// Rows in other currencies are ignored, never converted. Same-day
/// duplicate [DayTotal] rows are summed (the DAO's GROUP BY already
/// guarantees unique days; the mapping stays total for hand-built
/// inputs, like the reports view models). Days with no rows are
/// zero-filled.
CalendarMonthView buildCalendarMonthView({
  required DatePeriod month,
  required String currencyCode,
  required List<DayTotal> expenseByDay,
  required List<DayTotal> incomeByDay,
  required List<DayTotal> transferByDay,
}) {
  Map<DateTime, ({int total, int count})> index(List<DayTotal> rows) {
    final byDay = <DateTime, ({int total, int count})>{};
    for (final row in rows) {
      if (row.currencyCode != currencyCode) continue;
      final day = dateOnly(row.day);
      final existing = byDay[day];
      byDay[day] = (
        total: (existing?.total ?? 0) + row.totalMinor,
        count: (existing?.count ?? 0) + row.count,
      );
    }
    return byDay;
  }

  final expense = index(expenseByDay);
  final income = index(incomeByDay);
  final transfer = index(transferByDay);

  var maxExpense = 0;
  final days = <CalendarDay>[];
  var cursor = month.start;
  while (!cursor.isAfter(month.end)) {
    final e = expense[dateOnly(cursor)];
    final i = income[dateOnly(cursor)];
    final t = transfer[dateOnly(cursor)];
    final expenseMinor = e?.total ?? 0;
    if (expenseMinor > maxExpense) maxExpense = expenseMinor;
    days.add(
      CalendarDay(
        day: dateOnly(cursor),
        expenseMinor: expenseMinor,
        expenseCount: e?.count ?? 0,
        incomeCount: i?.count ?? 0,
        transferCount: t?.count ?? 0,
      ),
    );
    cursor = dayAfter(cursor);
  }

  return CalendarMonthView(
    month: month,
    currencyCode: currencyCode,
    days: days,
    maxExpenseMinor: maxExpense,
  );
}
