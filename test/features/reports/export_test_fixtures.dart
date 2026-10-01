import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/reports/data/report_export_data.dart';
import 'package:budgetwise/features/reports/domain/insights.dart';
import 'package:budgetwise/features/reports/domain/period_comparison.dart';
import 'package:budgetwise/features/reports/domain/report_periods.dart';
import 'package:budgetwise/features/reports/domain/report_view_models.dart';

/// Shared fixtures for the report-export tests (not a test file itself).
TypeTotal typeTotal(TransactionType type, String currency, int totalMinor) =>
    TypeTotal(
      type: type,
      currencyCode: currency,
      totalMinor: totalMinor,
      count: 1,
    );

DonutView sampleDonutView() => const DonutView(
  currencyCode: 'PHP',
  slices: [
    DonutSlice(
      categoryId: 'food',
      categoryName: 'Food',
      totalMinor: 8000,
      shareBasisPoints: 8000,
    ),
    DonutSlice(
      categoryId: null,
      categoryName: null,
      totalMinor: 2000,
      shareBasisPoints: 2000,
    ),
  ],
  totalMinor: 10000,
);

InsightsView sampleInsightsView() => InsightsView(
  currencyCode: 'PHP',
  period: monthlyPeriod(DateTime(2026, 9, 15)),
  averageDailySpendMinor: 333,
  biggestExpense: LargestTransaction(
    transactionId: 't1',
    amountMinor: 8000,
    currencyCode: 'PHP',
    occurredAt: DateTime(2026, 9, 5),
    payee: 'Grocery',
  ),
  topCategory: const CategoryTotal(
    categoryId: 'food',
    categoryName: 'Food',
    currencyCode: 'PHP',
    totalMinor: 8000,
    count: 3,
  ),
  busiestDay: DayTotal(
    day: DateTime(2026, 9, 5),
    currencyCode: 'PHP',
    totalMinor: 8000,
    count: 3,
  ),
);

PeriodComparisonView sampleComparisonView() => PeriodComparisonView(
  currencyCode: 'PHP',
  currentPeriod: monthlyPeriod(DateTime(2026, 9, 15)),
  comparisonPeriod: monthlyPeriod(DateTime(2026, 8, 15)),
  mode: ReportComparisonMode.monthOverMonth,
  income: const ComparisonRow(currentMinor: 50000, previousMinor: 30000),
  expense: const ComparisonRow(currentMinor: 10000, previousMinor: 6000),
  net: const ComparisonRow(currentMinor: 40000, previousMinor: 24000),
  categories: const [
    CategoryComparisonRow(
      categoryId: 'food',
      categoryName: 'Food',
      currentMinor: 8000,
      previousMinor: 4000,
    ),
  ],
);

/// A fully-populated [ReportExportData] for PDF tests.
ReportExportData assembleSampleData() => assembleReportExportData(
  currencyCode: 'PHP',
  periodLabel: 'Sep 1 – Sep 30, 2026',
  uncategorizedLabel: 'Uncategorized',
  typeTotals: [
    typeTotal(TransactionType.income, 'PHP', 50000),
    typeTotal(TransactionType.expense, 'PHP', 10000),
  ],
  donutView: sampleDonutView(),
  insightsView: sampleInsightsView(),
  comparisonView: sampleComparisonView(),
  comparisonPeriodLabel: 'Aug 1 – Aug 31, 2026',
);
