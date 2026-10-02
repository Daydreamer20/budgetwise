import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/ai/domain/anomaly_detector.dart';
import 'package:budgetwise/features/ai/domain/monthly_summary.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';

/// Injectable "now" for the insights card. Plain [Provider] (not a
/// clock object) so golden tests can pin the current month with a plain
/// `overrideWithValue`.
final Provider<DateTime> aiInsightsNowProvider = Provider<DateTime>(
  (ref) => DateTime.now(),
);

/// The current month-start-day month the insights are computed for.
final Provider<DatePeriod> aiInsightsCurrentMonthProvider =
    Provider<DatePeriod>((ref) {
      return monthlyPeriod(
        ref.watch(aiInsightsNowProvider),
        monthStartDay: ref.watch(reportsMonthStartDayProvider),
      );
    });

/// Raw per-category monthly history feeding the pure detector.
///
/// Built from [ReportsDao] aggregates (never raw SQL in the UI layer):
/// one `sumByCategory` per baseline month plus the current month, and a
/// single `sumByDay` over the baseline window whose day rows mark the
/// observed months. Null when no report currency is available.
@immutable
class AiInsightsInput {
  /// Creates the input.
  const new({
    required this.period,
    required this.currencyCode,
    required this.histories,
    required this.baselineMonthlyTotalsMinor,
    required this.baselineMonthCount,
  });

  /// The current month being analyzed.
  final DatePeriod period;

  /// ISO 4217 currency code of every amount.
  final String currencyCode;

  /// Per-category spend histories (observed baseline months only).
  final List<CategorySpendHistory> histories;

  /// Total expense per observed baseline month, oldest → newest.
  final List<int> baselineMonthlyTotalsMinor;

  /// How many baseline months were observed.
  final int baselineMonthCount;
}

/// The anomaly + summary aggregates for one baseline month per category
/// query round; null when there is no currency to analyze.
final FutureProvider<AiInsightsInput?> aiInsightsInputProvider =
    FutureProvider<AiInsightsInput?>((ref) async {
      final currency = ref.watch(effectiveReportCurrencyProvider);
      if (currency == null) return null;
      final dao = ref.watch(reportsDaoProvider);
      final monthStartDay = ref.watch(reportsMonthStartDayProvider);
      final current = ref.watch(aiInsightsCurrentMonthProvider);

      // Baseline months, oldest → newest.
      final baselineMonths = <DatePeriod>[];
      var cursor = current;
      for (var i = 0; i < anomalyBaselineMonths; i++) {
        cursor = previousMonthlyPeriod(cursor, monthStartDay: monthStartDay);
        baselineMonths.insert(0, cursor);
      }

      // Expense totals by category for every baseline month + the
      // current month. Seven small GROUP BY queries — the DAO indexes
      // (schema v4) serve them; the math stays in the pure detector.
      final byMonth = <DatePeriod, List<CategoryTotal>>{};
      for (final m in baselineMonths) {
        byMonth[m] = await dao.sumByCategory(
          ReportFilter(period: m, types: const {TransactionType.expense}),
        );
      }
      final currentByCategory = await dao.sumByCategory(
        ReportFilter(period: current, types: const {TransactionType.expense}),
      );

      // Observed months: any ledger activity (any type) in the month.
      // One query over the whole baseline window, bucketed in Dart.
      final baselineWindow = DatePeriod(
        start: baselineMonths.first.start,
        end: baselineMonths.last.end,
      );
      final activity = await dao.sumByDay(
        ReportFilter(
          period: baselineWindow,
          types: const {
            TransactionType.expense,
            TransactionType.income,
            TransactionType.transfer,
          },
        ),
      );
      final observedMonths = baselineMonths
          .where((m) => activity.any((d) => m.contains(d.day)))
          .toList();

      // Align per-category totals to the observed months (explicit
      // zeros — sumByCategory omits zero-spend categories).
      final names = <String?, String?>{};
      final perCategory = <String?, List<int>>{};
      final monthTotals = List<int>.filled(observedMonths.length, 0);
      for (var i = 0; i < observedMonths.length; i++) {
        for (final row in byMonth[observedMonths[i]]!) {
          if (row.currencyCode != currency) continue;
          monthTotals[i] += row.totalMinor;
          names[row.categoryId] = row.categoryName;
          perCategory.putIfAbsent(
            row.categoryId,
            () => List<int>.filled(observedMonths.length, 0),
          )[i] = row.totalMinor;
        }
      }
      final currentTotals = <String?, int>{};
      for (final row in currentByCategory) {
        if (row.currencyCode != currency) continue;
        currentTotals.update(
          row.categoryId,
          (v) => v + row.totalMinor,
          ifAbsent: () => row.totalMinor,
        );
        names.putIfAbsent(row.categoryId, () => row.categoryName);
      }

      final histories = <CategorySpendHistory>[];
      for (final id in {...perCategory.keys, ...currentTotals.keys}) {
        histories.add(
          CategorySpendHistory(
            categoryId: id,
            categoryName: names[id],
            currencyCode: currency,
            baselineSpendMinor:
                perCategory[id] ?? List<int>.filled(observedMonths.length, 0),
            currentSpendMinor: currentTotals[id] ?? 0,
          ),
        );
      }
      return AiInsightsInput(
        period: current,
        currencyCode: currency,
        histories: histories,
        baselineMonthlyTotalsMinor: monthTotals,
        baselineMonthCount: observedMonths.length,
      );
    });

/// View model for the AI insights card: anomalies + monthly summary.
///
/// Every figure derives from [aiInsightsInputProvider] via the pure
/// [detectAnomalies] / [buildMonthlySummary] — the card widget only
/// formats and lays out. Null when there is no currency to analyze.
@immutable
class AiInsightsView {
  /// Creates the view.
  const new({
    required this.period,
    required this.currencyCode,
    required this.anomalies,
    required this.summary,
    required this.baselineMonthCount,
  });

  /// The current month being analyzed.
  final DatePeriod period;

  /// ISO 4217 currency code of every amount.
  final String currencyCode;

  /// Flagged categories, most notable first.
  final List<SpendingAnomaly> anomalies;

  /// The monthly summary sentence data; null with too little history.
  final MonthlySummaryData? summary;

  /// How many baseline months were observed.
  final int baselineMonthCount;

  /// The most notable anomaly; null when there are none.
  SpendingAnomaly? get biggestAnomaly =>
      anomalies.isEmpty ? null : anomalies.first;
}

/// Builds the card's view model from the DAO-backed input.
final FutureProvider<AiInsightsView?> aiInsightsViewProvider =
    FutureProvider<AiInsightsView?>((ref) async {
      final input = await ref.watch(aiInsightsInputProvider.future);
      if (input == null) return null;
      final currentTotal = input.histories.fold<int>(
        0,
        (sum, h) => sum + h.currentSpendMinor,
      );
      return AiInsightsView(
        period: input.period,
        currencyCode: input.currencyCode,
        anomalies: detectAnomalies(input.histories),
        summary: buildMonthlySummary(
          month: input.period,
          currencyCode: input.currencyCode,
          baselineMonthlyTotals: input.baselineMonthlyTotalsMinor,
          currentTotalMinor: currentTotal,
        ),
        baselineMonthCount: input.baselineMonthCount,
      );
    });
