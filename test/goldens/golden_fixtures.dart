import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/budgets.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/ai/data/ai_insights_providers.dart';
import 'package:budgetwise/features/ai/domain/anomaly_detector.dart';
import 'package:budgetwise/features/ai/domain/monthly_summary.dart';
import 'package:budgetwise/features/budgets/data/budget_spend.dart';
import 'package:budgetwise/features/budgets/data/budgets_providers.dart';
import 'package:budgetwise/features/calendar/domain/calendar_heat.dart';
import 'package:budgetwise/features/dashboard/data/dashboard_budgets_providers.dart';
import 'package:budgetwise/features/reports/domain/insights.dart';
import 'package:budgetwise/features/reports/domain/net_worth_series.dart';
import 'package:budgetwise/features/reports/domain/period_comparison.dart';
import 'package:budgetwise/features/reports/domain/report_periods.dart';
import 'package:budgetwise/features/reports/domain/report_view_models.dart';
import 'package:budgetwise/features/reports/domain/savings_rate.dart';

/// The pinned "today" every golden fixture is built around.
///
/// No golden fixture may call `DateTime.now()`: the pinned date keeps
/// "days left" labels, period labels and pacing deterministic across
/// runs. 2026-09-15 is mid-month so elapsed/remaining splits are
/// non-trivial.
final DateTime goldenToday = DateTime(2026, 9, 15);

/// September 2026 as a half-open month window.
DatePeriod goldenSeptember() =>
    DatePeriod(start: DateTime(2026, 9), end: DateTime(2026, 10));

/// The pinned report period selection: the whole of September 2026 as an
/// explicit custom range, so no preset resolution can depend on "now".
ReportPeriodSelection goldenPeriodSelection() => ReportPeriodSelection(
  preset: ReportPeriodPreset.custom,
  customStart: DateTime(2026, 9),
  customEnd: DateTime(2026, 9, 30),
);

/// Fixture accounts: a USD cash account and a PHP bank account.
List<Account> goldenAccounts() => [
  Account(
    id: 'ga-cash',
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'USD',
    openingBalanceMinor: 100000,
    openingDate: DateTime(2026, 9),
    isArchived: false,
    sortOrder: 0,
    createdAt: DateTime(2026, 9),
    updatedAt: DateTime(2026, 9),
  ),
  Account(
    id: 'ga-bank',
    name: 'Bank',
    type: AccountType.bank,
    currencyCode: 'PHP',
    openingBalanceMinor: 5000000,
    openingDate: DateTime(2026, 9),
    isArchived: false,
    sortOrder: 1,
    createdAt: DateTime(2026, 9),
    updatedAt: DateTime(2026, 9),
  ),
];

Category _category(String id, String name, CategoryKind kind, int order) =>
    Category(
      id: id,
      name: name,
      kind: kind,
      isArchived: false,
      sortOrder: order,
      createdAt: DateTime(2026, 9),
      updatedAt: DateTime(2026, 9),
    );

/// Fixture categories: three expense, one income.
List<Category> goldenExpenseCategories() => [
  _category('gc-groceries', 'Groceries', CategoryKind.expense, 0),
  _category('gc-transport', 'Transport', CategoryKind.expense, 1),
  _category('gc-fun', 'Fun', CategoryKind.expense, 2),
];

/// Fixture income categories.
List<Category> goldenIncomeCategories() => [
  _category('gc-salary', 'Salary', CategoryKind.income, 0),
];

Transaction _tx({
  required String id,
  required TransactionType type,
  required int amountMinor,
  required String currencyCode,
  required String accountId,
  required String? categoryId,
  required String payee,
  required int day,
}) => Transaction(
  id: id,
  type: type,
  amountMinor: amountMinor,
  currencyCode: currencyCode,
  accountId: accountId,
  categoryId: categoryId,
  payee: payee,
  occurredAt: DateTime(2026, 9, day),
  createdAt: DateTime(2026, 9, day),
  updatedAt: DateTime(2026, 9, day),
);

/// Fixture ledger for September 2026, newest first.
///
/// The expense figures intentionally match the budget spends below, so the
/// dashboard summary card and the budget card tell a consistent story:
/// Groceries $100 of $500, Transport $255 of $300, Fun $300 of $200.
List<Transaction> goldenTransactions() => [
  _tx(
    id: 'gt-1',
    type: TransactionType.expense,
    amountMinor: 10000,
    currencyCode: 'USD',
    accountId: 'ga-cash',
    categoryId: 'gc-groceries',
    payee: 'Supermarket',
    day: 14,
  ),
  _tx(
    id: 'gt-2',
    type: TransactionType.expense,
    amountMinor: 25500,
    currencyCode: 'USD',
    accountId: 'ga-cash',
    categoryId: 'gc-transport',
    payee: 'Jeepney',
    day: 13,
  ),
  _tx(
    id: 'gt-3',
    type: TransactionType.expense,
    amountMinor: 100000,
    currencyCode: 'PHP',
    accountId: 'ga-bank',
    categoryId: 'gc-groceries',
    payee: 'Palengke',
    day: 12,
  ),
  _tx(
    id: 'gt-4',
    type: TransactionType.expense,
    amountMinor: 30000,
    currencyCode: 'USD',
    accountId: 'ga-cash',
    categoryId: 'gc-fun',
    payee: 'Cinema',
    day: 10,
  ),
  _tx(
    id: 'gt-5',
    type: TransactionType.income,
    amountMinor: 200000,
    currencyCode: 'USD',
    accountId: 'ga-cash',
    categoryId: 'gc-salary',
    payee: 'Employer',
    day: 1,
  ),
];

/// Fixture budgets, all monthly and anchored on September 2026: one
/// on-track (20%), one warning (85%), one over (150%).
List<Budget> goldenBudgets() => [
  Budget(
    id: 'gb-groceries',
    name: 'Groceries',
    scope: BudgetScope.overall,
    amountMinor: 50000,
    currencyCode: 'USD',
    periodType: BudgetPeriodType.monthly,
    anchorStartDate: DateTime(2026, 9),
    rolloverEnabled: false,
    isActive: true,
    isArchived: false,
    createdAt: DateTime(2026, 9),
    updatedAt: DateTime(2026, 9),
  ),
  Budget(
    id: 'gb-transport',
    name: 'Transport',
    scope: BudgetScope.overall,
    amountMinor: 30000,
    currencyCode: 'USD',
    periodType: BudgetPeriodType.monthly,
    anchorStartDate: DateTime(2026, 9),
    rolloverEnabled: false,
    isActive: true,
    isArchived: false,
    createdAt: DateTime(2026, 9),
    updatedAt: DateTime(2026, 9),
  ),
  Budget(
    id: 'gb-fun',
    name: 'Fun',
    scope: BudgetScope.overall,
    amountMinor: 20000,
    currencyCode: 'USD',
    periodType: BudgetPeriodType.monthly,
    anchorStartDate: DateTime(2026, 9),
    rolloverEnabled: false,
    isActive: true,
    isArchived: false,
    createdAt: DateTime(2026, 9),
    updatedAt: DateTime(2026, 9),
  ),
];

/// Builds the [BudgetView] fixtures: spend comes from the matching
/// [goldenTransactions] rows and `today` is pinned to [goldenToday], so
/// percents, pacing and "days left" never drift.
List<BudgetView> goldenBudgetViews() {
  final budgets = goldenBudgets();
  final spends = {
    'gb-groceries': ['gt-1'],
    'gb-transport': ['gt-2'],
    'gb-fun': ['gt-4'],
  };
  final byId = {for (final tx in goldenTransactions()) tx.id: tx};
  return [
    for (final budget in budgets)
      BudgetView(
        budget: budget,
        allocations: const [],
        aggregate: aggregateBudgetSpend(
          spec: BudgetSpendSpec.forBudget(budget, monthStartDay: 1),
          transactions: [for (final id in spends[budget.id]!) byId[id]!],
          allocatedByCategoryMinor: const {},
          today: goldenToday,
        ),
      ),
  ];
}

/// The [DashboardBudgets] the dashboard card renders, derived from the
/// fixture views with the real pure functions (risk ranking and the
/// safe-to-spend formula).
DashboardBudgets goldenDashboardBudgets() {
  final views = goldenBudgetViews();
  return DashboardBudgets(
    topByRisk: rankBudgetsByRisk(views),
    safeToSpendByCurrency: safeToSpendByCurrency(views),
  );
}

/// Fixture donut: Food 60%, Uncategorized 40% (PHP).
DonutView goldenDonutView() => buildDonutView([
  const CategoryTotal(
    categoryId: 'c1',
    categoryName: 'Food',
    currencyCode: 'PHP',
    totalMinor: 6000,
    count: 2,
  ),
  const CategoryTotal(
    categoryId: null,
    categoryName: null,
    currencyCode: 'PHP',
    totalMinor: 4000,
    count: 1,
  ),
], currencyCode: 'PHP');

/// Fixture income-vs-expense bars over September 2026 (PHP).
IncomeExpenseBarsView goldenBarsView() => buildIncomeExpenseBars(
  incomeByDay: [
    DayTotal(
      day: DateTime(2026, 9, 5),
      currencyCode: 'PHP',
      totalMinor: 10000,
      count: 1,
    ),
  ],
  expenseByDay: [
    DayTotal(
      day: DateTime(2026, 9, 6),
      currencyCode: 'PHP',
      totalMinor: 7000,
      count: 2,
    ),
  ],
  months: [goldenSeptember()],
  currencyCode: 'PHP',
);

/// Fixture savings-rate view derived from the fixture bars, so the card
/// and the bar chart always agree in goldens. September 2026: ₱100 income,
/// ₱70 expense → 30.0%.
SavingsRateView goldenSavingsRateView() => buildSavingsRateView(
  buckets: goldenBarsView().buckets,
  currencyCode: 'PHP',
);

/// Fixture daily-spend line over September 2026 (PHP).
DailySpendView goldenDailySpendView() => buildDailySpendView(
  expenseByDay: [
    DayTotal(
      day: DateTime(2026, 9, 6),
      currencyCode: 'PHP',
      totalMinor: 7000,
      count: 2,
    ),
  ],
  period: goldenSeptember(),
  currencyCode: 'PHP',
);

/// Fixture budget overlay: a ₱80 budget with ₱70 cumulative spend (PHP).
BudgetOverlayView goldenBudgetOverlayView() => buildBudgetOverlay(
  budgetId: 'b-1',
  budgetName: 'Food',
  currencyCode: 'PHP',
  period: goldenSeptember(),
  budgetEffectiveMinor: 8000,
  expenseByDay: [
    DayTotal(
      day: DateTime(2026, 9, 6),
      currencyCode: 'PHP',
      totalMinor: 7000,
      count: 2,
    ),
  ],
);

/// Fixture net-worth trend (PHP).
List<CurrencyNetWorthSeries> goldenNetWorth() => [
  CurrencyNetWorthSeries(
    currencyCode: 'PHP',
    points: [
      NetWorthPoint(date: DateTime(2026, 9), netWorthMinor: 10000),
      NetWorthPoint(date: DateTime(2026, 9, 2), netWorthMinor: 12000),
      NetWorthPoint(date: DateTime(2026, 9, 30), netWorthMinor: 15000),
    ],
  ),
];

/// Fixture insights: ₱100 spend over September 2026 (30 days), so the
/// average is ₱3.33/day; the biggest expense is the ₱50 'Jollibee' row.
InsightsView goldenInsightsView() => buildInsightsView(
  expenseByCategory: [
    const CategoryTotal(
      categoryId: 'c1',
      categoryName: 'Food',
      currencyCode: 'PHP',
      totalMinor: 6000,
      count: 2,
    ),
    const CategoryTotal(
      categoryId: 'c2',
      categoryName: 'Transport',
      currencyCode: 'PHP',
      totalMinor: 4000,
      count: 1,
    ),
  ],
  expenseByDay: [
    DayTotal(
      day: DateTime(2026, 9, 5),
      currencyCode: 'PHP',
      totalMinor: 2000,
      count: 1,
    ),
    DayTotal(
      day: DateTime(2026, 9, 6),
      currencyCode: 'PHP',
      totalMinor: 8000,
      count: 2,
    ),
  ],
  biggestExpense: LargestTransaction(
    transactionId: 't-1',
    amountMinor: 5000,
    currencyCode: 'PHP',
    occurredAt: DateTime(2026, 9, 6),
    payee: 'Jollibee',
    categoryId: 'c1',
    categoryName: 'Food',
  ),
  period: customPeriod(DateTime(2026, 9), DateTime(2026, 9, 30)),
  currencyCode: 'PHP',
);

/// Fixture AI insights view: September 2026, one σ anomaly and a
/// "more" monthly summary.
AiInsightsView goldenAiInsightsView() => AiInsightsView(
  period: monthlyPeriod(goldenToday),
  currencyCode: 'PHP',
  anomalies: const [
    SpendingAnomaly(
      categoryId: 'c1',
      categoryName: 'Food',
      currencyCode: 'PHP',
      currentSpendMinor: 1200000,
      baselineMeanMinor: 800000,
      stdDevMinor: 100000,
      sigmaBasisPoints: 40000,
      hasZeroVariance: false,
    ),
  ],
  summary: MonthlySummaryData(
    month: monthlyPeriod(goldenToday),
    currencyCode: 'PHP',
    totalMinor: 2500000,
    averageMinor: 2000000,
    baselineMonthCount: 6,
    direction: SummaryDirection.more,
    changePercent: 25,
  ),
  baselineMonthCount: 6,
);

/// Fixture period comparison: September 2026 vs August 2026 (PHP),
/// month-over-month.
PeriodComparisonView goldenComparisonView() => buildPeriodComparison(
  currencyCode: 'PHP',
  currentPeriod: customPeriod(DateTime(2026, 9), DateTime(2026, 9, 30)),
  comparisonPeriod: previousEqualPeriod(
    customPeriod(DateTime(2026, 9), DateTime(2026, 9, 30)),
  ),
  mode: ReportComparisonMode.monthOverMonth,
  currentByType: const [
    TypeTotal(
      type: TransactionType.income,
      currencyCode: 'PHP',
      totalMinor: 10000,
      count: 1,
    ),
    TypeTotal(
      type: TransactionType.expense,
      currencyCode: 'PHP',
      totalMinor: 10000,
      count: 3,
    ),
  ],
  previousByType: const [
    TypeTotal(
      type: TransactionType.income,
      currencyCode: 'PHP',
      totalMinor: 9000,
      count: 1,
    ),
    TypeTotal(
      type: TransactionType.expense,
      currencyCode: 'PHP',
      totalMinor: 8000,
      count: 2,
    ),
  ],
  currentByCategory: const [
    CategoryTotal(
      categoryId: 'c1',
      categoryName: 'Food',
      currencyCode: 'PHP',
      totalMinor: 6000,
      count: 2,
    ),
  ],
  previousByCategory: const [
    CategoryTotal(
      categoryId: 'c1',
      categoryName: 'Food',
      currencyCode: 'PHP',
      totalMinor: 5000,
      count: 1,
    ),
  ],
);

DayTotal _goldenCalDayTotal(int day, int totalMinor, int count) => DayTotal(
  day: DateTime(2026, 9, day),
  currencyCode: 'PHP',
  totalMinor: totalMinor,
  count: count,
);

/// Fixture calendar month view for September 2026 (PHP): expenses on the
/// 5th (2 rows, the month's busiest day), the 12th and the 20th; income on
/// the 6th; a transfer on the 7th. Deterministic — no `DateTime.now()`.
CalendarMonthView goldenCalendarMonthView() => buildCalendarMonthView(
  month: customPeriod(DateTime(2026, 9), DateTime(2026, 9, 30)),
  currencyCode: 'PHP',
  expenseByDay: [
    _goldenCalDayTotal(5, 10000, 2),
    _goldenCalDayTotal(12, 4500, 1),
    _goldenCalDayTotal(20, 2000, 3),
  ],
  incomeByDay: [_goldenCalDayTotal(6, 100000, 1)],
  transferByDay: [_goldenCalDayTotal(7, 5000, 1)],
);
