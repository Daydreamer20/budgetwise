import 'dart:async';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/daos/budgets_dao.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/budgets.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/accounts/data/accounts_providers.dart';
import 'package:budgetwise/features/budgets/data/budget_service.dart';
import 'package:budgetwise/features/budgets/data/budget_spend.dart';
import 'package:budgetwise/features/setup/data/setup_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:meta/meta.dart';

/// One allocation row joined with its category, for display.
typedef BudgetAllocationView = ({BudgetCategory allocation, Category category});

/// BudgetsDao from the app database.
///
/// UI reads budgets through the stream providers below, never this
/// directly (except the service, which writes through it).
final Provider<BudgetsDao> budgetsDaoProvider = Provider(
  (ref) => ref.watch(appDatabaseProvider).budgetsDao,
);

/// BudgetService on the app database.
///
/// UI creates/updates/archives/deletes budgets through the service (never
/// raw DAO writes) so validation and the atomic write stay in one place.
final Provider<BudgetService> budgetServiceProvider = Provider(
  (ref) => BudgetService(ref.watch(appDatabaseProvider)),
);

/// Active, non-archived budgets, ordered by name then creation time.
final StreamProvider<List<Budget>> activeBudgetsProvider =
    StreamProvider<List<Budget>>((ref) {
      return ref.watch(budgetsDaoProvider).watchBudgets();
    });

/// Archived budgets, ordered by name then creation time.
final StreamProvider<List<Budget>> archivedBudgetsProvider =
    StreamProvider<List<Budget>>((ref) {
      return ref
          .watch(budgetsDaoProvider)
          .watchBudgets(includeArchived: true)
          .map((budgets) => budgets.where((b) => b.isArchived).toList());
    });

/// One live budget by `id`; emits null when it is gone.
final StreamProviderFamily<Budget?, String> budgetStreamProvider =
    StreamProvider.family<Budget?, String>((ref, id) {
      return ref.watch(budgetsDaoProvider).watchBudgetById(id);
    });

/// Live allocations of `id` joined with their categories, ordered by
/// category name.
final StreamProviderFamily<List<BudgetAllocationView>, String>
budgetAllocationsProvider =
    StreamProvider.family<List<BudgetAllocationView>, String>((ref, id) {
      return ref.watch(budgetsDaoProvider).watchBudgetAllocations(id);
    });

/// Everything the budgets UI needs for one budget: the row, its
/// allocations, live progress for the canonical period, and the period
/// history.
///
/// Null while the budget row is still loading; null (as data) once the
/// budget is gone — the detail screen pops on that transition.
///
/// The transaction and allocation streams are combined manually with a
/// [StreamController] (combine-latest), not with `asyncExpand`: drift's
/// watch-query teardown races with rapid resubscription and can stall the
/// provider (see DECISIONS.md). The transaction window comes from the
/// [BudgetSpendSpec] derived from the latest budget row, so a budget edit
/// (new anchor, new period type) rebuilds this provider with a fresh
/// window instead of switching an inner subscription mid-flight.
final StreamProviderFamily<BudgetView?, String> budgetViewProvider =
    StreamProvider.family<BudgetView?, String>((ref, budgetId) {
      final transactionsDao = ref.watch(transactionsDaoProvider);
      final budgetsDao = ref.watch(budgetsDaoProvider);
      final rowAsync = ref.watch(budgetStreamProvider(budgetId));
      if (rowAsync.isLoading) return const Stream<BudgetView?>.empty();
      if (rowAsync.hasError) {
        return Stream<BudgetView?>.error(
          rowAsync.error!,
          rowAsync.stackTrace ?? StackTrace.empty,
        );
      }
      final row = rowAsync.value;
      // The budget was deleted (or never existed): emit null as data.
      if (row == null) return Stream<BudgetView?>.value(null);
      final spec = BudgetSpendSpec.forBudget(
        row,
        monthStartDay: ref.watch(monthStartDayProvider).value ?? 1,
      );

      final controller = StreamController<BudgetView?>();
      List<Transaction>? latestTransactions;
      List<BudgetAllocationView>? latestAllocations;

      void emitIfReady() {
        final transactions = latestTransactions;
        final allocations = latestAllocations;
        if (transactions == null) return;
        if (spec.scope != BudgetScope.overall && allocations == null) return;
        final allocatedByCategory = <String, int>{
          for (final view in allocations ?? const <BudgetAllocationView>[])
            view.allocation.categoryId: view.allocation.allocatedMinor,
        };
        controller.add(
          BudgetView(
            budget: row,
            allocations: allocations ?? const <BudgetAllocationView>[],
            aggregate: aggregateBudgetSpend(
              spec: spec,
              transactions: transactions,
              allocatedByCategoryMinor: allocatedByCategory,
              today: dateOnly(DateTime.now()),
            ),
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
      if (spec.scope == BudgetScope.overall) {
        allocationsSub = null;
      } else {
        allocationsSub = budgetsDao.watchBudgetAllocations(budgetId).listen((
          allocations,
        ) {
          latestAllocations = allocations;
          emitIfReady();
        });
      }

      ref.onDispose(() async {
        await transactionsSub.cancel();
        await allocationsSub?.cancel();
        await controller.close();
      });

      return controller.stream;
    });

/// Everything one budget's UI needs, in one value.
@immutable
class BudgetView {
  /// Creates the view.
  const new({
    required this.budget,
    required this.allocations,
    required this.aggregate,
  });

  /// The budget row.
  final Budget budget;

  /// Allocation rows joined with their categories (empty for overall).
  final List<BudgetAllocationView> allocations;

  /// Progress for the canonical period plus the period history.
  final BudgetSpendAggregate aggregate;
}
