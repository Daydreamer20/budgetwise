import 'package:budgetwise/features/budgets/data/budgets_providers.dart';
import 'package:budgetwise/features/budgets/domain/budget_progress.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';

/// How many budgets the dashboard card lists.
const int topBudgetCount = 3;

/// What the dashboard budget card needs: the riskiest budgets and the
/// per-currency "safe to spend today" figure.
@immutable
class DashboardBudgets {
  /// Creates the value.
  const new({required this.topByRisk, required this.safeToSpendByCurrency});

  /// Up to [topBudgetCount] budget views, riskiest first (see
  /// [rankBudgetsByRisk]).
  final List<BudgetView> topByRisk;

  /// Currency code → safe-to-spend-today in minor units (see
  /// [safeToSpendByCurrency]).
  final Map<String, int> safeToSpendByCurrency;
}

/// Budget views for every active budget, combined into the dashboard
/// card's inputs. Null while any piece is still loading.
///
/// This is a plain [Provider], not a stream: [budgetViewProvider] already
/// does the drift-stream combining per budget, so this layer just derives
/// synchronously. Every `ref.watch` below is reactive — an add, edit,
/// delete, or undo anywhere in the ledger re-runs this provider and the
/// card updates live. A view whose budget vanished mid-flight is dropped
/// (the active list re-emits without it right after).
final Provider<DashboardBudgets?> dashboardBudgetsProvider =
    Provider<DashboardBudgets?>((ref) {
      final budgets = ref.watch(activeBudgetsProvider).value;
      if (budgets == null) return null;
      final views = <BudgetView>[];
      for (final budget in budgets) {
        final viewAsync = ref.watch(budgetViewProvider(budget.id));
        // Still loading: no data yet. hasValue is false for AsyncLoading
        // and true for AsyncData(null), so a deleted budget is skipped
        // rather than blanking the whole card.
        if (!viewAsync.hasValue) return null;
        final view = viewAsync.value;
        if (view != null) views.add(view);
      }
      final ranked = rankBudgetsByRisk(views);
      return DashboardBudgets(
        topByRisk: ranked.take(topBudgetCount).toList(),
        safeToSpendByCurrency: safeToSpendByCurrency(views),
      );
    });

/// Ranks budget views by risk: over-budget first, then warning, then
/// on-track (per [budgetHealth]); within each group, higher percent-used
/// first; ties broken by budget name so the order is stable.
///
/// Pure: no I/O, trivially unit-testable.
List<BudgetView> rankBudgetsByRisk(Iterable<BudgetView> views) {
  final ranked = views.toList()
    ..sort((a, b) {
      final group = _riskGroup(a).compareTo(_riskGroup(b));
      if (group != 0) return group;
      final percent = b.aggregate.progress.percentUsedBasisPoints.compareTo(
        a.aggregate.progress.percentUsedBasisPoints,
      );
      if (percent != 0) return percent;
      return (a.budget.name ?? '').compareTo(b.budget.name ?? '');
    });
  return ranked;
}

/// Risk group for the dashboard ranking: 0 = over, 1 = warning, 2 =
/// on-track. Reuses [budgetHealth] so the dashboard ranks exactly what
/// the budgets screen colors.
int _riskGroup(BudgetView view) =>
    switch (budgetHealth(view.aggregate.progress)) {
      BudgetHealth.over => 0,
      BudgetHealth.warning => 1,
      BudgetHealth.onTrack => 2,
    };

/// Per-currency safe-to-spend-today in minor units.
///
/// Formula (also logged in DECISIONS.md): for each budget in [views] with
/// `daysRemaining > 0`, `max(remainingMinor, 0) ~/ daysRemaining`
/// (integer division truncating toward zero; both operands are
/// non-negative after the clamp, so this is a plain floor), summed per
/// currency code. An over-budget budget contributes 0, never a negative
/// number; a budget whose period is over (no days left) contributes
/// nothing. Every eligible currency gets a row even when its total is 0.
///
/// Pure: no I/O, trivially unit-testable.
Map<String, int> safeToSpendByCurrency(Iterable<BudgetView> views) {
  final totals = <String, int>{};
  for (final view in views) {
    final progress = view.aggregate.progress;
    final daysLeft = progress.daysRemaining;
    if (daysLeft <= 0) continue;
    final clamped = progress.remainingMinor < 0 ? 0 : progress.remainingMinor;
    final perDay = clamped ~/ daysLeft;
    totals.update(
      view.budget.currencyCode,
      (total) => total + perDay,
      ifAbsent: () => perDay,
    );
  }
  return totals;
}
