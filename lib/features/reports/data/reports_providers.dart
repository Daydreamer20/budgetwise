import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/accounts/data/accounts_providers.dart';
import 'package:budgetwise/features/budgets/data/budget_spend.dart';
import 'package:budgetwise/features/budgets/data/budgets_providers.dart';
import 'package:budgetwise/features/reports/domain/net_worth_series.dart';
import 'package:budgetwise/features/reports/domain/report_view_models.dart';
import 'package:budgetwise/features/setup/data/setup_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

/// How many monthly periods the reports screen covers.
const int reportsMonthCount = 6;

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

/// The monthly periods the reports screen covers, oldest → newest.
///
/// Six months ending with the current month-start-day period; all charts
/// share these periods so figures stay comparable across the screen.
final Provider<List<DatePeriod>> reportsMonthsProvider = Provider((ref) {
  final monthStartDay = ref.watch(reportsMonthStartDayProvider);
  final today = dateOnly(DateTime.now());
  var current = monthlyPeriod(today, monthStartDay: monthStartDay);
  final months = <DatePeriod>[current];
  for (var i = 1; i < reportsMonthCount; i++) {
    current = previousMonthlyPeriod(current, monthStartDay: monthStartDay);
    months.insert(0, current);
  }
  return months;
});

/// The full window covered by [reportsMonthsProvider], inclusive.
final Provider<DatePeriod> reportsWindowProvider = Provider((ref) {
  final months = ref.watch(reportsMonthsProvider);
  return DatePeriod(start: months.first.start, end: months.last.end);
});

/// Currencies present in the window, ordered by total volume descending.
///
/// Account currencies with no transactions are appended so the net-worth
/// chart can still select a currency that only holds opening balances.
final FutureProvider<List<String>> reportCurrenciesProvider =
    FutureProvider<List<String>>((ref) async {
      final dao = ref.watch(reportsDaoProvider);
      final window = ref.watch(reportsWindowProvider);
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
      final window = ref.watch(reportsWindowProvider);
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
      final window = ref.watch(reportsWindowProvider);
      return dao.sumByDay(
        ReportFilter(period: window, types: const {TransactionType.expense}),
      );
    });

/// Per-day income totals over the whole window.
final FutureProvider<List<DayTotal>> reportsDailyIncomeProvider =
    FutureProvider<List<DayTotal>>((ref) {
      final dao = ref.watch(reportsDaoProvider);
      final window = ref.watch(reportsWindowProvider);
      return dao.sumByDay(
        ReportFilter(period: window, types: const {TransactionType.income}),
      );
    });

/// The grouped income-vs-expense bars view model; null without a currency.
final FutureProvider<IncomeExpenseBarsView?> incomeExpenseBarsViewProvider =
    FutureProvider<IncomeExpenseBarsView?>((ref) async {
      final income = await ref.watch(reportsDailyIncomeProvider.future);
      final expense = await ref.watch(reportsDailyExpenseProvider.future);
      final months = ref.watch(reportsMonthsProvider);
      final currency = ref.watch(effectiveReportCurrencyProvider);
      if (currency == null) return null;
      return buildIncomeExpenseBars(
        incomeByDay: income,
        expenseByDay: expense,
        months: months,
        currencyCode: currency,
      );
    });

/// The daily-spend line view model for the current month; null without a
/// currency.
final FutureProvider<DailySpendView?> dailySpendViewProvider =
    FutureProvider<DailySpendView?>((ref) async {
      final expense = await ref.watch(reportsDailyExpenseProvider.future);
      final months = ref.watch(reportsMonthsProvider);
      final currency = ref.watch(effectiveReportCurrencyProvider);
      if (currency == null) return null;
      return buildDailySpendView(
        expenseByDay: expense,
        period: months.last,
        currencyCode: currency,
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
/// aggregates in the budget's canonical period and currency.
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
/// a currency.
final FutureProvider<List<CurrencyNetWorthSeries>?> netWorthTrendViewProvider =
    FutureProvider<List<CurrencyNetWorthSeries>?>((ref) async {
      final accounts = await ref.watch(reportsAccountsProvider.future);
      final transactions = await ref.watch(reportsLedgerProvider.future);
      final window = ref.watch(reportsWindowProvider);
      final currency = ref.watch(effectiveReportCurrencyProvider);
      if (currency == null) return null;
      final series = NetWorthSeries.reconstruct(
        accounts: accounts,
        transactions: transactions,
        period: window,
      );
      return series.where((s) => s.currencyCode == currency).toList();
    });
