import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/reports/data/report_export_data.dart';
import 'package:budgetwise/features/reports/domain/period_comparison.dart';
import 'package:budgetwise/features/reports/domain/report_periods.dart';
import 'package:flutter_test/flutter_test.dart';

import 'export_test_fixtures.dart';

void main() {
  group('ReportSummary.fromTypeTotals', () {
    test('sums income and expense of the given currency', () {
      final summary = ReportSummary.fromTypeTotals([
        typeTotal(TransactionType.income, 'PHP', 50000),
        typeTotal(TransactionType.expense, 'PHP', 10000),
      ], currencyCode: 'PHP');
      expect(summary.incomeMinor, 50000);
      expect(summary.expenseMinor, 10000);
      expect(summary.netMinor, 40000);
      expect(summary.currencyCode, 'PHP');
    });

    test('ignores transfers and other currencies', () {
      final summary = ReportSummary.fromTypeTotals([
        typeTotal(TransactionType.transfer, 'PHP', 20000),
        typeTotal(TransactionType.income, 'USD', 70000),
        typeTotal(TransactionType.expense, 'USD', 9000),
        typeTotal(TransactionType.expense, 'PHP', 10000),
      ], currencyCode: 'PHP');
      expect(summary.incomeMinor, 0);
      expect(summary.expenseMinor, 10000);
      expect(summary.netMinor, -10000);
    });

    test('empty totals give a zero summary', () {
      final summary = ReportSummary.fromTypeTotals(
        const [],
        currencyCode: 'PHP',
      );
      expect(summary.incomeMinor, 0);
      expect(summary.expenseMinor, 0);
      expect(summary.netMinor, 0);
    });
  });

  group('assembleReportExportData', () {
    test('category rows match the donut slices in order', () {
      final data = assembleReportExportData(
        currencyCode: 'PHP',
        periodLabel: 'Sep 1 – Sep 30, 2026',
        uncategorizedLabel: 'Uncategorized',
        typeTotals: [
          typeTotal(TransactionType.income, 'PHP', 50000),
          typeTotal(TransactionType.expense, 'PHP', 10000),
        ],
        donutView: sampleDonutView(),
        insightsView: sampleInsightsView(),
        comparisonView: null,
      );
      expect(data.currencyCode, 'PHP');
      expect(data.periodLabel, 'Sep 1 – Sep 30, 2026');
      expect(data.expenseTotalMinor, 10000);
      expect(data.summary.incomeMinor, 50000);
      expect(data.summary.expenseMinor, 10000);
      expect(data.summary.netMinor, 40000);
      expect(data.categoryRows, hasLength(2));
      expect(data.categoryRows[0].categoryName, 'Food');
      expect(data.categoryRows[0].totalMinor, 8000);
      expect(data.categoryRows[0].shareBasisPoints, 8000);
      // A null slice name resolves to the uncategorized label.
      expect(data.categoryRows[1].categoryName, 'Uncategorized');
      expect(data.categoryRows[1].totalMinor, 2000);
      expect(data.categoryRows[1].shareBasisPoints, 2000);
      expect(data.insights, isNotNull);
      expect(data.comparison, isNull);
      expect(data.comparisonPeriodLabel, isNull);
      expect(data.isEmpty, isFalse);
    });

    test('keeps a non-empty comparison with its period label', () {
      final data = assembleReportExportData(
        currencyCode: 'PHP',
        periodLabel: 'Sep 1 – Sep 30, 2026',
        uncategorizedLabel: 'Uncategorized',
        typeTotals: [typeTotal(TransactionType.expense, 'PHP', 10000)],
        donutView: sampleDonutView(),
        insightsView: sampleInsightsView(),
        comparisonView: sampleComparisonView(),
        comparisonPeriodLabel: 'Aug 1 – Aug 31, 2026',
      );
      expect(data.comparison, isNotNull);
      expect(data.comparisonPeriodLabel, 'Aug 1 – Aug 31, 2026');
      expect(data.comparison!.expense.currentMinor, 10000);
      expect(data.comparison!.expense.previousMinor, 6000);
    });

    test('drops an empty comparison view', () {
      final emptyComparison = PeriodComparisonView(
        currencyCode: 'PHP',
        currentPeriod: monthlyPeriod(DateTime(2026, 9, 15)),
        comparisonPeriod: monthlyPeriod(DateTime(2026, 8, 15)),
        mode: ReportComparisonMode.monthOverMonth,
        income: const ComparisonRow(currentMinor: 0, previousMinor: 0),
        expense: const ComparisonRow(currentMinor: 0, previousMinor: 0),
        net: const ComparisonRow(currentMinor: 0, previousMinor: 0),
        categories: const [],
      );
      final data = assembleReportExportData(
        currencyCode: 'PHP',
        periodLabel: 'Sep 1 – Sep 30, 2026',
        uncategorizedLabel: 'Uncategorized',
        typeTotals: [typeTotal(TransactionType.expense, 'PHP', 10000)],
        donutView: sampleDonutView(),
        insightsView: sampleInsightsView(),
        comparisonView: emptyComparison,
        comparisonPeriodLabel: 'Aug 1 – Aug 31, 2026',
      );
      expect(data.comparison, isNull);
      expect(data.comparisonPeriodLabel, isNull);
    });

    test('no donut view gives empty rows and totals', () {
      final data = assembleReportExportData(
        currencyCode: 'PHP',
        periodLabel: 'Sep 1 – Sep 30, 2026',
        uncategorizedLabel: 'Uncategorized',
        typeTotals: const [],
        donutView: null,
        insightsView: null,
        comparisonView: null,
      );
      expect(data.categoryRows, isEmpty);
      expect(data.expenseTotalMinor, 0);
      expect(data.isEmpty, isTrue);
    });
  });

  group('ReportExportData.empty', () {
    test('is an empty report with just the period label', () {
      final data = ReportExportData.empty(periodLabel: 'All time');
      expect(data.periodLabel, 'All time');
      expect(data.isEmpty, isTrue);
      expect(data.categoryRows, isEmpty);
      expect(data.comparison, isNull);
    });
  });
}
