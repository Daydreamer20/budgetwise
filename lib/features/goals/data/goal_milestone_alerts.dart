import 'dart:async';

import 'package:budgetwise/core/database/daos/goals_dao.dart';
import 'package:budgetwise/features/goals/data/goals_providers.dart';
import 'package:budgetwise/features/goals/domain/goal_progress.dart';
import 'package:budgetwise/features/notifications/data/notification_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Live [GoalWithSaved]s for every goal (archived included), or null
/// while still loading.
///
/// A plain [Provider]: the stream providers already do the drift work, so
/// this layer just gathers the values (the same derivation shape as the
/// budget threshold tracker's `_budgetViewsProvider`).
final Provider<List<GoalWithSaved>?> _goalProgressProvider =
    Provider<List<GoalWithSaved>?>((ref) {
      return ref.watch(allGoalsProvider).value;
    });

/// Goal milestone crossings not yet handed to the notification
/// scheduler, oldest first.
///
/// Watched by the notification triggers (see
/// `notificationTriggersProvider`), which diff previous vs next and fire
/// the scheduler's `notifyGoalMilestones` for exactly the fresh events.
/// [GoalMilestoneAlerts] listens to `_goalProgressProvider` — which
/// reacts to the contributions stream through the goals DAO's
/// `watchGoalsWithSaved` — and diffs progress through
/// [newlyCrossedMilestones], so every contribution, withdrawal, edit, or
/// target change is evaluated.
///
/// The fired-set is persisted in the Settings table (see
/// `NotificationSettings.goalMilestonesFired`): a milestone fires once
/// per (goal, milestone) ever — withdrawals do not un-fire it,
/// re-crossing does not re-fire it, and an app restart does not re-fire
/// it (see DECISIONS.md). Archived goals are skipped for evaluation but
/// their fired entries are kept, so unarchiving never re-fires; deleted
/// goals are pruned from the map.
final NotifierProvider<GoalMilestoneAlerts, List<GoalMilestoneEvent>>
goalMilestoneAlertsProvider =
    NotifierProvider<GoalMilestoneAlerts, List<GoalMilestoneEvent>>(
      GoalMilestoneAlerts.new,
    );

/// Evaluates goal milestones and exposes unacknowledged events.
///
/// The provider is keep-alive (not auto-dispose): the fired-set and the
/// event list survive navigating away and back.
///
/// Data changes are observed with [Ref.listen], not [Ref.watch]:
/// [Notifier.build] must produce the initial state exactly once —
/// re-running it on every data change would wipe the event list.
class GoalMilestoneAlerts extends Notifier<List<GoalMilestoneEvent>> {
  /// Fired milestones per goal id (basis points). Loaded once from the
  /// Settings table, then kept as the in-memory source of truth and
  /// written through on every change.
  final Map<String, Set<int>> _fired = <String, Set<int>>{};

  Future<void>? _loadTask;

  @override
  List<GoalMilestoneEvent> build() {
    ref.listen<List<GoalWithSaved>?>(_goalProgressProvider, (_, goals) {
      // Null while loading: skip, so pruning below never drops live
      // goals on a partial snapshot.
      if (goals != null) {
        unawaited(_evaluate(goals));
      }
    });
    // The listener skips the initial value, so evaluate it after build
    // completes (state must not mutate during build). Re-running on an
    // unchanged snapshot is a no-op: the fired-set only emits newly
    // crossed milestones.
    final initial = ref.read(_goalProgressProvider);
    if (initial != null) {
      unawaited(
        Future.microtask(() {
          if (ref.mounted) {
            unawaited(_evaluate(initial));
          }
        }),
      );
    }
    return <GoalMilestoneEvent>[];
  }

  /// Loads the persisted fired-set once (shared by concurrent calls).
  Future<void> _ensureLoaded() async {
    _loadTask ??= () async {
      final persisted = await ref
          .read(notificationSettingsProvider)
          .goalMilestonesFired();
      _fired
        ..clear()
        ..addAll(persisted);
    }();
    await _loadTask;
  }

  /// Evaluates [goals] and appends fresh milestone events.
  Future<void> _evaluate(List<GoalWithSaved> goals) async {
    await _ensureLoaded();
    if (!ref.mounted) {
      return;
    }
    final fresh = <GoalMilestoneEvent>[];
    var changed = false;
    final liveIds = <String>{};
    for (final entry in goals) {
      final goal = entry.goal;
      liveIds.add(goal.id);
      if (goal.isArchived) {
        continue;
      }
      final fired = _fired[goal.id] ?? const <int>{};
      final crossed = newlyCrossedMilestones(
        savedMinor: entry.savedMinor,
        targetMinor: goal.targetAmountMinor,
        alreadyFired: fired,
      );
      if (crossed.isNotEmpty) {
        _fired[goal.id] = {...fired, ...crossed};
        changed = true;
        fresh.addAll([
          for (final basisPoints in crossed)
            GoalMilestoneEvent(
              goalId: goal.id,
              goalName: goal.name,
              milestoneBps: basisPoints,
            ),
        ]);
      }
    }
    // Prune deleted goals. Archived goals stay in the map (their rows are
    // in `goals` too, just skipped above) so unarchiving never re-fires.
    final pruned = _fired.keys.where((id) => !liveIds.contains(id)).toList();
    for (final id in pruned) {
      _fired.remove(id);
      changed = true;
    }
    if (changed) {
      await ref
          .read(notificationSettingsProvider)
          .setGoalMilestonesFired(_fired);
    }
    if (fresh.isNotEmpty && ref.mounted) {
      state = [...state, ...fresh];
    }
  }
}
