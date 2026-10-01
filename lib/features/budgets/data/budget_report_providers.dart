import 'dart:async';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/budgets.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/accounts/data/accounts_providers.dart';
import 'package:budgetwise/features/budgets/data/budget_spend.dart';
import 'package:budgetwise/features/budgets/data/budgets_providers.dart';
import 'package:budgetwise/features/budgets/domain/budget_report.dart';
import 'package:budgetwise/features/setup/data/setup_providers.dart';
import 'package:budgetwise/features/transactions/data/transactions_providers.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:meta/meta.dart';

/// Everything the report needs, watched live.
///
/// The transaction window covers the same periods as the detail screen's
/// history (one unseen carry-seed period plus [budgetHistoryDepth]
/// displayed periods); the report re-derives per-category spend for the
/// selected period from these rows.
@immutable
class BudgetReportSource {
  /// Creates the source.
  const new({
    required this.budget,
    required this.monthStartDay,
    required this.transactions,
    required this.allocations,
    required this.categories,
  });

  /// The budget row.
  final Budget budget;

  /// Effective month-start day (the budget's own wins over the global).
  final int monthStartDay;

  /// Expense transactions inside the watched window, budget currency
  /// filtering still to apply.
  final List<Transaction> transactions;

  /// Allocation rows joined with their categories (empty for overall).
  final List<BudgetAllocationView> allocations;

  /// All categories, for names and overall-scope top-level discovery.
  final List<Category> categories;
}

/// Live report inputs for one budget; emits null when the budget is gone.
///
/// Manual combine-latest (same shape as `budgetViewProvider`): the
/// transaction and allocation/category streams are subscribed
/// independently instead of `asyncExpand`-chained, so drift's watch-query
/// teardown cannot stall the provider (see DECISIONS.md).
final StreamProviderFamily<BudgetReportSource?, String>
budgetReportSourceProvider = StreamProvider.family<BudgetReportSource?, String>(
  (ref, budgetId) {
    final transactionsDao = ref.watch(transactionsDaoProvider);
    final budgetsDao = ref.watch(budgetsDaoProvider);
    final categoriesDao = ref.watch(categoriesDaoProvider);
    final rowAsync = ref.watch(budgetStreamProvider(budgetId));
    if (rowAsync.isLoading) return const Stream<BudgetReportSource?>.empty();
    if (rowAsync.hasError) {
      return Stream<BudgetReportSource?>.error(
        rowAsync.error!,
        rowAsync.stackTrace ?? StackTrace.empty,
      );
    }
    final row = rowAsync.value;
    if (row == null) return Stream<BudgetReportSource?>.value(null);
    final monthStartDay = ref.watch(monthStartDayProvider).value ?? 1;
    final spec = BudgetSpendSpec.forBudget(row, monthStartDay: monthStartDay);

    final controller = StreamController<BudgetReportSource?>();
    List<Transaction>? latestTransactions;
    List<BudgetAllocationView>? latestAllocations;
    List<Category>? latestCategories;

    void emitIfReady() {
      final transactions = latestTransactions;
      final allocations = latestAllocations;
      final categories = latestCategories;
      if (transactions == null || categories == null) return;
      if (row.scope != BudgetScope.overall && allocations == null) return;
      controller.add(
        BudgetReportSource(
          budget: row,
          monthStartDay: monthStartDay,
          transactions: transactions,
          allocations: allocations ?? const <BudgetAllocationView>[],
          categories: categories,
        ),
      );
    }

    final transactionsSub = transactionsDao
        .watchTransactions(
          from: spec.queryStart,
          to: spec.queryEndExclusive,
          type: TransactionType.expense,
        )
        .listen((transactions) {
          latestTransactions = transactions;
          emitIfReady();
        });
    final StreamSubscription<List<BudgetAllocationView>>? allocationsSub;
    if (row.scope == BudgetScope.overall) {
      allocationsSub = null;
    } else {
      allocationsSub = budgetsDao.watchBudgetAllocations(budgetId).listen((
        allocations,
      ) {
        latestAllocations = allocations;
        emitIfReady();
      });
    }
    final categoriesSub = categoriesDao.watchCategories().listen((categories) {
      latestCategories = categories;
      emitIfReady();
    });

    ref.onDispose(() async {
      await transactionsSub.cancel();
      await allocationsSub?.cancel();
      await categoriesSub.cancel();
      await controller.close();
    });

    return controller.stream;
  },
);

/// Selected period of the report, as an index into the displayed periods
/// (oldest → newest); defaults to the newest (current) period.
///
/// Auto-dispose family: the selection resets when the report screen
/// closes.
final StateProviderFamily<int, String> budgetReportPeriodIndexProvider =
    StateProvider.autoDispose.family<int, String>(
      (ref, budgetId) => budgetHistoryDepth - 1,
    );

/// Everything the report screen renders for one budget.
///
/// Null while the source is loading (or errored — the screen reads the
/// source provider for those states); null as data once the budget is
/// gone, so the screen can pop itself.
@immutable
class BudgetReportView {
  /// Creates the view.
  const new({
    required this.budgetName,
    required this.periodType,
    required this.currencyCode,
    required this.periods,
    required this.selectedIndex,
    required this.report,
  });

  /// Display name of the budget (null = unnamed).
  final String? budgetName;

  /// Period type, for labeling the period chips.
  final BudgetPeriodType periodType;

  /// ISO 4217 currency of the budget.
  final String currencyCode;

  /// The [budgetHistoryDepth] displayed periods, oldest → newest.
  final List<DatePeriod> periods;

  /// Index into [periods] of the selected period.
  final int selectedIndex;

  /// The per-category report for the selected period.
  final BudgetReport report;
}

/// Derives the report for the selected period from the live source.
///
/// The per-category spend comes from the same aggregation as the detail
/// screen: scoped budgets run [aggregateBudgetSpend] against a spec whose
/// canonical period is the selected one (rollover carry never enters
/// per-category lines, so the narrower window is exact); overall budgets
/// fold the watched expense rows directly, since top-level category
/// discovery is report-specific. Both paths apply the identical filters:
/// expense type, budget currency, and the selected period window.
final ProviderFamily<BudgetReportView?, String> budgetReportProvider =
    Provider.family<BudgetReportView?, String>((ref, budgetId) {
      final source = ref.watch(budgetReportSourceProvider(budgetId)).value;
      if (source == null) return null;
      final budget = source.budget;
      final spec = BudgetSpendSpec.forBudget(
        budget,
        monthStartDay: source.monthStartDay,
      );
      // The oldest entry only seeds the detail history's carry chain;
      // the report shows the same displayed periods.
      final periods = spec.periods.sublist(1);
      final selectedIndex = ref
          .watch(budgetReportPeriodIndexProvider(budgetId))
          .clamp(0, periods.length - 1);
      final period = periods[selectedIndex];

      final allocatedByCategory = <String, int>{
        for (final view in source.allocations)
          view.allocation.categoryId: view.allocation.allocatedMinor,
      };
      final spentByCategory = _spentByCategoryInPeriod(source, period);
      final categoriesById = <String, CategoryDisplay>{
        for (final category in source.categories)
          category.id: (name: category.name, parentId: category.parentId),
      };
      return BudgetReportView(
        budgetName: budget.name,
        periodType: budget.periodType,
        currencyCode: budget.currencyCode,
        periods: periods,
        selectedIndex: selectedIndex,
        report: buildBudgetReport(
          period: period,
          scope: budget.scope,
          allocatedMinorByCategoryId: allocatedByCategory,
          categoriesById: categoriesById,
          spentMinorByCategoryId: spentByCategory,
        ),
      );
    });

/// Expense spend in [period] keyed by the transaction's own category id.
///
/// Scoped budgets reuse [aggregateBudgetSpend] with a spec anchored so
/// [period] is canonical — its per-category lines are exactly the detail
/// screen's category math for that period. Overall budgets fold the rows
/// directly (top-level discovery happens in [buildBudgetReport]).
Map<String, int> _spentByCategoryInPeriod(
  BudgetReportSource source,
  DatePeriod period,
) {
  final budget = source.budget;
  if (budget.scope != BudgetScope.overall) {
    // Anchor a spec on the selected period: monthly/weekly windows are
    // re-derived from the period start; one-time budgets keep the
    // explicit range. Carry never enters per-category lines, so the
    // narrower window is exact.
    final synthetic = budget.copyWith(
      anchorStartDate: period.start,
      customEndDate: budget.periodType == BudgetPeriodType.custom
          ? Value(period.end)
          : Value(budget.customEndDate),
    );
    final aggregate = aggregateBudgetSpend(
      spec: BudgetSpendSpec.forBudget(
        synthetic,
        monthStartDay: source.monthStartDay,
      ),
      transactions: source.transactions,
      allocatedByCategoryMinor: {
        for (final view in source.allocations)
          view.allocation.categoryId: view.allocation.allocatedMinor,
      },
      today: dateOnly(DateTime.now()),
    );
    return {
      for (final line in aggregate.progress.categoryProgress)
        line.categoryId: line.spentMinor,
    };
  }
  final spent = <String, int>{};
  for (final transaction in source.transactions) {
    if (transaction.currencyCode != budget.currencyCode) continue;
    final categoryId = transaction.categoryId;
    if (categoryId == null) continue;
    if (!period.contains(dateOnly(transaction.occurredAt))) continue;
    spent.update(
      categoryId,
      (sum) => sum + transaction.amountMinor,
      ifAbsent: () => transaction.amountMinor,
    );
  }
  return spent;
}
