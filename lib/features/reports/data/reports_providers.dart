import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/accounts/data/accounts_providers.dart';
import 'package:budgetwise/features/budgets/data/budget_spend.dart';
import 'package:budgetwise/features/budgets/data/budgets_providers.dart';
import 'package:budgetwise/features/reports/domain/insights.dart';
import 'package:budgetwise/features/reports/domain/net_worth_series.dart';
import 'package:budgetwise/features/reports/domain/period_comparison.dart';
import 'package:budgetwise/features/reports/domain/report_periods.dart';
import 'package:budgetwise/features/reports/domain/report_view_models.dart';
import 'package:budgetwise/features/reports/domain/savings_rate.dart';
import 'package:budgetwise/features/setup/data/setup_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

/// [ReportsDao] from the app database.
///
/// UI reads report aggregates through the providers below, never this
/// directly — charts receive pre-aggregated view models (PLAN.md Phase 3
/// acceptance criterion).
final Provider<ReportsDao> reportsDaoProvider = Provider(
  (ref) => ref.watch(appDatabaseProvider).reportsDao,
);

/// The month-start day (1–31) from settings, defaulting to 1 while the
/// settings stream is still loading.
final Provider<int> reportsMonthStartDayProvider = Provider(
  (ref) => ref.watch(monthStartDayProvider).value ?? 1,
);

/// The user's period selection, driven by the shared period picker widget.
///
/// The default keeps the six-month window the reports screen showed
/// before the picker existed. Every chart view-model provider below
/// watches the resolved window, so picking a period re-runs them all.
final StateProvider<ReportPeriodSelection> reportPeriodSelectionProvider =
    StateProvider<ReportPeriodSelection>((ref) => defaultReportPeriodSelection);

/// The resolved report window; null means "all time" (no date
/// restriction — [ReportFilter.period] accepts null).
final Provider<DatePeriod?> reportWindowProvider = Provider<DatePeriod?>((ref) {
  final selection = ref.watch(reportPeriodSelectionProvider);
  final monthStartDay = ref.watch(reportsMonthStartDayProvider);
  return resolveReportPeriod(
    selection,
    today: DateTime.now(),
    monthStartDay: monthStartDay,
  );
});

/// The window with "all time" bounded to the last 12 month-start-day
/// months — the finite domain for the bar buckets, the daily line, and
/// the net-worth trend. The donut and the currency list aggregate the
/// unbounded [reportWindowProvider] instead.
final Provider<DatePeriod> reportBoundedWindowProvider = Provider<DatePeriod>((
  ref,
) {
  final window = ref.watch(reportWindowProvider);
  if (window != null) return window;
  return trailingMonthsPeriod(
    DateTime.now(),
    12,
    monthStartDay: ref.watch(reportsMonthStartDayProvider),
  );
});

/// Monthly buckets for the income-vs-expense bars: the month-start-day
/// months covering the (bounded) window, oldest → newest, so figures
/// stay comparable across the screen.
final Provider<List<DatePeriod>> reportBarBucketsProvider = Provider((ref) {
  final window = ref.watch(reportBoundedWindowProvider);
  final monthStartDay = ref.watch(reportsMonthStartDayProvider);
  return monthlyPeriodsCovering(window, monthStartDay: monthStartDay);
});

/// MoM vs YoY toggle for the comparison card.
final StateProvider<ReportComparisonMode> reportComparisonModeProvider =
    StateProvider<ReportComparisonMode>(
      (ref) => ReportComparisonMode.monthOverMonth,
    );

/// The window the selected window is compared against; null when the
/// selection is "all time" (there is nothing to compare against).
final Provider<DatePeriod?> comparisonWindowProvider = Provider<DatePeriod?>((
  ref,
) {
  final window = ref.watch(reportWindowProvider);
  if (window == null) return null;
  final monthStartDay = ref.watch(reportsMonthStartDayProvider);
  return switch (ref.watch(reportComparisonModeProvider)) {
    ReportComparisonMode.monthOverMonth => previousEqualPeriod(
      window,
      monthStartDay: monthStartDay,
    ),
    ReportComparisonMode.yearOverYear => samePeriodLastYear(
      window,
      monthStartDay: monthStartDay,
    ),
  };
});

/// Currencies present in the window, ordered by total volume descending.
///
/// Account currencies with no transactions are appended so the net-worth
/// chart can still select a currency that only holds opening balances.
final FutureProvider<List<String>> reportCurrenciesProvider =
    FutureProvider<List<String>>((ref) async {
      final dao = ref.watch(reportsDaoProvider);
      final window = ref.watch(reportWindowProvider);
      final totals = await dao.sumByType(ReportFilter(period: window));
      final volumes = <String, int>{};
      for (final t in totals) {
        volumes.update(
          t.currencyCode,
          (v) => v + t.totalMinor,
          ifAbsent: () => t.totalMinor,
        );
      }
      final accounts = await ref.watch(reportsAccountsProvider.future);
      final ordered = volumes.keys.toList()
        ..sort((a, b) => volumes[b]!.compareTo(volumes[a]!));
      for (final account in accounts) {
        if (!ordered.contains(account.currencyCode)) {
          ordered.add(account.currencyCode);
        }
      }
      return ordered;
    });

/// The currency the user picked on the reports screen; null means "the
/// default" (first of [reportCurrenciesProvider]).
final StateProvider<String?> reportCurrencySelectionProvider =
    StateProvider<String?>((ref) => null);

/// The currency the charts render; null when there is no data at all.
final Provider<String?> effectiveReportCurrencyProvider = Provider<String?>((
  ref,
) {
  final selected = ref.watch(reportCurrencySelectionProvider);
  final available =
      ref.watch(reportCurrenciesProvider).value ?? const <String>[];
  if (selected != null && available.contains(selected)) return selected;
  return available.isEmpty ? null : available.first;
});

/// Expense totals by category over the whole window (the donut's source).
final FutureProvider<List<CategoryTotal>> reportsCategoryExpenseProvider =
    FutureProvider<List<CategoryTotal>>((ref) {
      final dao = ref.watch(reportsDaoProvider);
      final window = ref.watch(reportWindowProvider);
      return dao.sumByCategory(
        ReportFilter(period: window, types: const {TransactionType.expense}),
      );
    });

/// The donut view model; null when no currency is available.
final FutureProvider<DonutView?> donutViewProvider = FutureProvider<DonutView?>(
  (ref) async {
    final totals = await ref.watch(reportsCategoryExpenseProvider.future);
    final currency = ref.watch(effectiveReportCurrencyProvider);
    if (currency == null) return null;
    return buildDonutView(totals, currencyCode: currency);
  },
);

/// Per-day expense and income totals over the whole window (the bars'
/// source — the mapping layer buckets them into months).
final FutureProvider<List<DayTotal>> reportsDailyExpenseProvider =
    FutureProvider<List<DayTotal>>((ref) {
      final dao = ref.watch(reportsDaoProvider);
      final window = ref.watch(reportWindowProvider);
      return dao.sumByDay(
        ReportFilter(period: window, types: const {TransactionType.expense}),
      );
    });

/// Per-day income totals over the whole window.
final FutureProvider<List<DayTotal>> reportsDailyIncomeProvider =
    FutureProvider<List<DayTotal>>((ref) {
      final dao = ref.watch(reportsDaoProvider);
      final window = ref.watch(reportWindowProvider);
      return dao.sumByDay(
        ReportFilter(period: window, types: const {TransactionType.income}),
      );
    });

/// The grouped income-vs-expense bars view model; null without a currency.
final FutureProvider<IncomeExpenseBarsView?> incomeExpenseBarsViewProvider =
    FutureProvider<IncomeExpenseBarsView?>((ref) async {
      final income = await ref.watch(reportsDailyIncomeProvider.future);
      final expense = await ref.watch(reportsDailyExpenseProvider.future);
      final months = ref.watch(reportBarBucketsProvider);
      final currency = ref.watch(effectiveReportCurrencyProvider);
      if (currency == null) return null;
      return buildIncomeExpenseBars(
        incomeByDay: income,
        expenseByDay: expense,
        months: months,
        currencyCode: currency,
      );
    });

/// The net-savings-rate view model over the bar buckets of the (bounded)
/// report window; null without a currency.
///
/// Derives from [incomeExpenseBarsViewProvider] — the per-month
/// income/expense buckets it already builds from the day aggregates —
/// so no new DAO query is needed and the two cards always agree on the
/// months. The pure [buildSavingsRateView] does the math; the card widget
/// only formats and lays out.
final FutureProvider<SavingsRateView?> savingsRateViewProvider =
    FutureProvider<SavingsRateView?>((ref) async {
      final bars = await ref.watch(incomeExpenseBarsViewProvider.future);
      final currency = ref.watch(effectiveReportCurrencyProvider);
      if (bars == null || currency == null) return null;
      return buildSavingsRateView(
        buckets: bars.buckets,
        currencyCode: currency,
      );
    });

/// The daily-spend line view model for the selected window (bounded to
/// the last 12 months for "all time"); null without a currency.
final FutureProvider<DailySpendView?> dailySpendViewProvider =
    FutureProvider<DailySpendView?>((ref) async {
      final expense = await ref.watch(reportsDailyExpenseProvider.future);
      final period = ref.watch(reportBoundedWindowProvider);
      final currency = ref.watch(effectiveReportCurrencyProvider);
      if (currency == null) return null;
      return buildDailySpendView(
        expenseByDay: expense,
        period: period,
        currencyCode: currency,
      );
    });

/// The period-comparison view model (income/expense/net + per-category
/// deltas); null when there is no currency or the selection is
/// "all time".
final FutureProvider<PeriodComparisonView?> periodComparisonViewProvider =
    FutureProvider<PeriodComparisonView?>((ref) async {
      final window = ref.watch(reportWindowProvider);
      final comparison = ref.watch(comparisonWindowProvider);
      if (window == null || comparison == null) return null;
      final currency = ref.watch(effectiveReportCurrencyProvider);
      if (currency == null) return null;
      final dao = ref.watch(reportsDaoProvider);
      final mode = ref.watch(reportComparisonModeProvider);
      final currentByType = await dao.sumByType(ReportFilter(period: window));
      final previousByType = await dao.sumByType(
        ReportFilter(period: comparison),
      );
      final currentByCategory = await dao.sumByCategory(
        ReportFilter(period: window, types: const {TransactionType.expense}),
      );
      final previousByCategory = await dao.sumByCategory(
        ReportFilter(
          period: comparison,
          types: const {TransactionType.expense},
        ),
      );
      return buildPeriodComparison(
        currencyCode: currency,
        currentPeriod: window,
        comparisonPeriod: comparison,
        mode: mode,
        currentByType: currentByType,
        previousByType: previousByType,
        currentByCategory: currentByCategory,
        previousByCategory: previousByCategory,
      );
    });

/// The budget selected for the cumulative-vs-budget overlay; null means
/// "the first active budget".
final StateProvider<String?> selectedOverlayBudgetProvider =
    StateProvider<String?>((ref) => null);

/// The cumulative-spend-vs-budget overlay view model; null when there are
/// no active budgets.
///
/// The budget line is the budget's effective amount (nominal + rollover
/// carry-in) from its progress math; daily spend comes from the reports
/// aggregates in the budget's canonical period and currency. This card is
/// anchored to the budget's own period, not the report window.
final FutureProvider<BudgetOverlayView?>
budgetOverlayViewProvider = FutureProvider<BudgetOverlayView?>((ref) async {
  final budgets = await ref.watch(activeBudgetsProvider.future);
  if (budgets.isEmpty) return null;
  final selectedId = ref.watch(selectedOverlayBudgetProvider);
  var budget = budgets.first;
  for (final candidate in budgets) {
    if (candidate.id == selectedId) {
      budget = candidate;
      break;
    }
  }
  final monthStartDay = ref.watch(reportsMonthStartDayProvider);
  final spec = BudgetSpendSpec.forBudget(budget, monthStartDay: monthStartDay);
  final dao = ref.watch(reportsDaoProvider);
  final days = await dao.sumByDay(
    ReportFilter(period: spec.period, types: const {TransactionType.expense}),
  );
  final view = await ref.watch(budgetViewProvider(budget.id).future);
  final effective =
      view?.aggregate.progress.effectiveBudgetMinor ?? budget.amountMinor;
  return buildBudgetOverlay(
    budgetId: budget.id,
    budgetName: budget.name,
    currencyCode: budget.currencyCode,
    period: spec.period,
    budgetEffectiveMinor: effective,
    expenseByDay: days,
  );
});

/// Live, non-archived accounts (the net-worth trend's source).
///
/// Matches the dashboard net-worth figure, which also uses non-archived
/// accounts.
final StreamProvider<List<Account>> reportsAccountsProvider =
    StreamProvider<List<Account>>((ref) {
      return ref.watch(accountsDaoProvider).watchAccounts();
    });

/// Every live ledger row (the net-worth trend's source).
///
/// Unbounded on purpose: balances before the window fold into the
/// starting point, and transfers (all types) are needed for the leg math.
final StreamProvider<List<Transaction>> reportsLedgerProvider =
    StreamProvider<List<Transaction>>((ref) {
      return ref.watch(transactionsDaoProvider).watchTransactions();
    });

/// The net-worth trend view model for the selected currency; null without
/// a currency. "All time" is bounded to the last 12 months.
final FutureProvider<List<CurrencyNetWorthSeries>?> netWorthTrendViewProvider =
    FutureProvider<List<CurrencyNetWorthSeries>?>((ref) async {
      final accounts = await ref.watch(reportsAccountsProvider.future);
      final transactions = await ref.watch(reportsLedgerProvider.future);
      final window = ref.watch(reportBoundedWindowProvider);
      final currency = ref.watch(effectiveReportCurrencyProvider);
      if (currency == null) return null;
      final series = NetWorthSeries.reconstruct(
        accounts: accounts,
        transactions: transactions,
        period: window,
      );
      return series.where((s) => s.currencyCode == currency).toList();
    });

/// Expense totals by category over the insights window (the strip's
/// source).
///
/// The window is the bounded report window — the strip needs a finite
/// day count for the average, and "all time" is bounded to the last 12
/// month-start-day months, like the daily-spend card.
final FutureProvider<List<CategoryTotal>> insightsCategoryExpenseProvider =
    FutureProvider<List<CategoryTotal>>((ref) {
      final dao = ref.watch(reportsDaoProvider);
      final window = ref.watch(reportBoundedWindowProvider);
      return dao.sumByCategory(
        ReportFilter(period: window, types: const {TransactionType.expense}),
      );
    });

/// Per-day expense totals over the insights window (the strip's source).
final FutureProvider<List<DayTotal>> insightsDailyExpenseProvider =
    FutureProvider<List<DayTotal>>((ref) {
      final dao = ref.watch(reportsDaoProvider);
      final window = ref.watch(reportBoundedWindowProvider);
      return dao.sumByDay(
        ReportFilter(period: window, types: const {TransactionType.expense}),
      );
    });

/// The single largest expense row in the insights window and the
/// effective currency; null when there is no spend.
final FutureProvider<LargestTransaction?> insightsBiggestExpenseProvider =
    FutureProvider<LargestTransaction?>((ref) {
      final dao = ref.watch(reportsDaoProvider);
      final window = ref.watch(reportBoundedWindowProvider);
      final currency = ref.watch(effectiveReportCurrencyProvider);
      if (currency == null) return null;
      return dao.largestTransaction(
        ReportFilter(period: window, types: const {TransactionType.expense}),
        currencyCode: currency,
      );
    });

/// The insights strip view model; null when there is no currency.
///
/// Every figure derives from the pre-aggregated providers above via the
/// pure [buildInsightsView] — the strip widget only formats and lays
/// out. Recomputes whenever the period selection (hence the bounded
/// window) or the currency changes.
final FutureProvider<InsightsView?> insightsViewProvider =
    FutureProvider<InsightsView?>((ref) async {
      final window = ref.watch(reportBoundedWindowProvider);
      final currency = ref.watch(effectiveReportCurrencyProvider);
      if (currency == null) return null;
      final byCategory = await ref.watch(
        insightsCategoryExpenseProvider.future,
      );
      final byDay = await ref.watch(insightsDailyExpenseProvider.future);
      final biggest = await ref.watch(insightsBiggestExpenseProvider.future);
      return buildInsightsView(
        expenseByCategory: byCategory,
        expenseByDay: byDay,
        biggestExpense: biggest,
        period: window,
        currencyCode: currency,
      );
    });
