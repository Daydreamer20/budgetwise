import 'dart:async';

import 'package:budgetwise/features/budgets/data/budgets_providers.dart';
import 'package:budgetwise/features/budgets/domain/thresholds.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Live [BudgetView]s for every active budget, or null while any piece
/// is still loading.
///
/// A plain [Provider]: [budgetViewProvider] already does the drift-stream
/// combining per budget, so this layer just gathers the views (the same
/// derivation shape as the dashboard budget card).
final Provider<List<BudgetView>?> _budgetViewsProvider =
    Provider<List<BudgetView>?>((ref) {
      final budgets = ref.watch(activeBudgetsProvider).value;
      if (budgets == null) return null;
      final views = <BudgetView>[];
      for (final budget in budgets) {
        final viewAsync = ref.watch(budgetViewProvider(budget.id));
        // Still loading: no data yet. hasValue is false for AsyncLoading
        // and true for AsyncData(null), so a deleted budget is skipped
        // rather than blanking the whole list.
        if (!viewAsync.hasValue) return null;
        final view = viewAsync.value;
        if (view != null) views.add(view);
      }
      return views;
    });

/// Unacknowledged threshold-crossing alerts, oldest first.
///
/// Watched by the budgets list screen's banner. [ThresholdAlerts]
/// listens to [_budgetViewsProvider] — which already reacts to the
/// transaction stream through [budgetViewProvider] — and diffs
/// percent-used through a [ThresholdTracker], so every transaction,
/// edit, undo, or threshold change is evaluated.
///
/// State is the unacknowledged list; dismissing the banner removes one
/// event via [ThresholdAlerts.acknowledge]. The fired-set itself lives in
/// the in-memory tracker, so an app restart re-alerts once for thresholds
/// the budget is already past (first observation baselines at 0%).
/// Notification wiring is explicitly out of scope (Phase 4).
final NotifierProvider<ThresholdAlerts, List<ThresholdEvent>>
thresholdAlertsProvider =
    NotifierProvider<ThresholdAlerts, List<ThresholdEvent>>(
      ThresholdAlerts.new,
    );

/// Evaluates budget alert thresholds and exposes unacknowledged events.
///
/// The provider is keep-alive (not auto-dispose): the fired-set and the
/// unacknowledged list survive navigating away from the budgets screen
/// and back, so a dismissed banner stays dismissed for the session.
///
/// Data changes are observed with [Ref.listen], not [Ref.watch]:
/// [Notifier.build] must produce the initial state exactly once —
/// re-running it on every data change would wipe the unacknowledged
/// list, and reading `state` inside `build` is illegal before the first
/// build completes.
class ThresholdAlerts extends Notifier<List<ThresholdEvent>> {
  final ThresholdTracker _tracker = ThresholdTracker();

  @override
  List<ThresholdEvent> build() {
    ref.listen<List<BudgetView>?>(_budgetViewsProvider, (_, views) {
      // Null while loading: skip, so pruning below never drops live
      // budgets on a partial snapshot.
      if (views != null) _evaluate(views);
    });
    // The listener skips the initial value, so evaluate it after build
    // completes (state must not mutate during build). Re-running on an
    // unchanged snapshot is a no-op: the tracker only emits newly
    // crossed thresholds.
    final initial = ref.read(_budgetViewsProvider);
    if (initial != null) {
      unawaited(
        Future.microtask(() {
          if (ref.mounted) _evaluate(initial);
        }),
      );
    }
    return <ThresholdEvent>[];
  }

  /// Evaluates [views] through the tracker and appends fresh events.
  void _evaluate(List<BudgetView> views) {
    final fresh = <ThresholdEvent>[];
    for (final view in views) {
      fresh.addAll(
        _tracker.evaluate(
          budgetId: view.budget.id,
          budgetName: view.budget.name,
          alertThresholdsJson: view.budget.alertThresholdsJson,
          percentUsedBps: view.aggregate.progress.percentUsedBasisPoints,
          periodStart: view.aggregate.progress.periodStart,
        ),
      );
    }
    _tracker.pruneExcept({for (final view in views) view.budget.id});
    if (fresh.isNotEmpty) {
      state = [...state, ...fresh];
    }
  }

  /// Acknowledges [event], removing it from the unacknowledged list.
  ///
  /// The banner dismisses one event at a time; the next pending event
  /// (if any) takes its place.
  void acknowledge(ThresholdEvent event) {
    state = [
      for (final e in state)
        if (e != event) e,
    ];
  }
}
