import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/features/reports/domain/insights.dart';
import 'package:budgetwise/features/reports/domain/period_comparison.dart';
import 'package:budgetwise/features/reports/domain/report_view_models.dart';
import 'package:meta/meta.dart';

/// Income/expense/net totals of a report window in one currency.
///
/// Built from the same `ReportsDao.sumByType` aggregate the comparison
/// card reads, so the PDF summary always matches the on-screen figures.
@immutable
class ReportSummary {
  /// Creates the summary.
  const new({
    required this.currencyCode,
    required this.incomeMinor,
    required this.expenseMinor,
  });

  /// Builds the summary from [TypeTotal] rows, keeping [currencyCode].
  ///
  /// Transfer rows are ignored (the report filter excludes them by
  /// default); other currencies are skipped, never converted.
  factory fromTypeTotals(
    List<TypeTotal> totals, {
    required String currencyCode,
  }) {
    var income = 0;
    var expense = 0;
    for (final total in totals) {
      if (total.currencyCode != currencyCode) continue;
      switch (total.type) {
        case TransactionType.income:
          income += total.totalMinor;
        case TransactionType.expense:
          expense += total.totalMinor;
        case TransactionType.transfer:
          break;
      }
    }
    return ReportSummary(
      currencyCode: currencyCode,
      incomeMinor: income,
      expenseMinor: expense,
    );
  }

  /// ISO 4217 currency code of the amounts.
  final String currencyCode;

  /// Income total in minor units (>= 0).
  final int incomeMinor;

  /// Expense total in minor units (>= 0).
  final int expenseMinor;

  /// Income minus expense; may be negative.
  int get netMinor => incomeMinor - expenseMinor;
}

/// One row of the PDF category-breakdown table.
@immutable
class CategoryBreakdownRow {
  /// Creates the row.
  const new({
    required this.categoryName,
    required this.totalMinor,
    required this.shareBasisPoints,
  });

  /// Display name of the category (the caller resolves uncategorized).
  final String categoryName;

  /// Spend in minor units (>= 0).
  final int totalMinor;

  /// Share of the expense total in basis points (10000 = 100%).
  final int shareBasisPoints;
}

/// Everything the PDF generator needs, assembled from the same view
/// models the reports screen renders — the PDF's numbers match the
/// screen by construction.
///
/// All money is integer minor units; the period label and the
/// uncategorized label arrive already localized from the presentation
/// layer so this file stays pure Dart (no Flutter imports).
@immutable
class ReportExportData {
  /// Creates the export data.
  const new({
    required this.currencyCode,
    required this.periodLabel,
    required this.summary,
    required this.categoryRows,
    required this.expenseTotalMinor,
    this.insights,
    this.comparison,
    this.comparisonPeriodLabel,
  });

  /// An empty report: title + period + the empty message only.
  ///
  /// Used when there is no currency with data at all.
  factory empty({required String periodLabel}) => ReportExportData(
    currencyCode: '',
    periodLabel: periodLabel,
    summary: const ReportSummary(
      currencyCode: '',
      incomeMinor: 0,
      expenseMinor: 0,
    ),
    categoryRows: const [],
    expenseTotalMinor: 0,
  );

  /// ISO 4217 currency code of every amount.
  final String currencyCode;

  /// Localized label of the report window (e.g. "Sep 1 – Sep 30, 2026").
  final String periodLabel;

  /// Income/expense/net of the window.
  final ReportSummary summary;

  /// Category breakdown rows, spend descending (the donut's slices).
  final List<CategoryBreakdownRow> categoryRows;

  /// Total expense of the window in minor units (the donut total).
  final int expenseTotalMinor;

  /// The insights strip view model; null when there is no spend.
  final InsightsView? insights;

  /// The period-comparison view model; null when the comparison card is
  /// hidden (all-time selection or no data).
  final PeriodComparisonView? comparison;

  /// Localized label of the comparison window (e.g. "Aug 1 – Aug 31,
  /// 2026"); null when [comparison] is null.
  final String? comparisonPeriodLabel;

  /// Whether the report has any figures at all.
  bool get isEmpty =>
      insights == null && summary.incomeMinor == 0 && summary.expenseMinor == 0;
}

/// Assembles [ReportExportData] from the reports screen's view models.
///
/// [uncategorizedLabel] is the localized label for null category names
/// (the same one the donut legend uses). The category rows are the
/// donut's slices in order, so the PDF table lists exactly what the
/// donut shows; the summary is built from [typeTotals], keeping only
/// [currencyCode] rows.
ReportExportData assembleReportExportData({
  required String currencyCode,
  required String periodLabel,
  required String uncategorizedLabel,
  required List<TypeTotal> typeTotals,
  required DonutView? donutView,
  required InsightsView? insightsView,
  required PeriodComparisonView? comparisonView,
  String? comparisonPeriodLabel,
}) {
  final slices = donutView?.slices ?? const <DonutSlice>[];
  return ReportExportData(
    currencyCode: currencyCode,
    periodLabel: periodLabel,
    summary: ReportSummary.fromTypeTotals(
      typeTotals,
      currencyCode: currencyCode,
    ),
    categoryRows: [
      for (final slice in slices)
        CategoryBreakdownRow(
          categoryName: slice.categoryName ?? uncategorizedLabel,
          totalMinor: slice.totalMinor,
          shareBasisPoints: slice.shareBasisPoints,
        ),
    ],
    expenseTotalMinor: donutView?.totalMinor ?? 0,
    insights: insightsView,
    comparison: comparisonView == null || comparisonView.isEmpty
        ? null
        : comparisonView,
    comparisonPeriodLabel: comparisonView == null || comparisonView.isEmpty
        ? null
        : comparisonPeriodLabel,
  );
}
