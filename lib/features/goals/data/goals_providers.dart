import 'dart:async';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/daos/goals_dao.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/goals/data/goals_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:meta/meta.dart';

/// GoalsDao from the app database.
///
/// UI reads goals through the stream providers below, never this
/// directly (except the service, which writes through it).
final Provider<GoalsDao> goalsDaoProvider = Provider(
  (ref) => ref.watch(appDatabaseProvider).goalsDao,
);

/// GoalsService on the app database.
///
/// UI creates/updates/archives/deletes goals and contributions through
/// the service (never raw DAO writes) so validation and the atomic write
/// stay in one place.
final Provider<GoalsService> goalsServiceProvider = Provider(
  (ref) => GoalsService(ref.watch(appDatabaseProvider)),
);

/// Active, non-archived goals with their saved totals, newest first.
final StreamProvider<List<GoalWithSaved>> activeGoalsProvider =
    StreamProvider<List<GoalWithSaved>>((ref) {
      return ref.watch(goalsDaoProvider).watchGoalsWithSaved();
    });

/// Every goal with its saved total, newest first (archived included).
///
/// The milestone tracker reads this: archived goals are skipped for
/// evaluation but their fired milestones are kept so unarchiving never
/// re-fires.
final StreamProvider<List<GoalWithSaved>> allGoalsProvider =
    StreamProvider<List<GoalWithSaved>>((ref) {
      return ref
          .watch(goalsDaoProvider)
          .watchGoalsWithSaved(includeArchived: true);
    });

/// Archived goals with their saved totals, newest first.
final StreamProvider<List<GoalWithSaved>> archivedGoalsProvider =
    StreamProvider<List<GoalWithSaved>>((ref) {
      return ref
          .watch(goalsDaoProvider)
          .watchGoalsWithSaved(includeArchived: true)
          .map((goals) => goals.where((g) => g.goal.isArchived).toList());
    });

/// Everything one goal's detail screen needs: the row, its saved total,
/// and its contribution history.
///
/// Null (as data) once the goal is gone — the detail screen pops on that
/// transition. The goal row and contribution streams are combined manually
/// with a [StreamController] (combine-latest), not with `asyncExpand`:
/// drift's watch-query teardown races with rapid resubscription and can
/// stall the provider (see DECISIONS.md).
final StreamProviderFamily<GoalDetail?, String> goalDetailProvider =
    StreamProvider.family<GoalDetail?, String>((ref, goalId) {
      final dao = ref.watch(goalsDaoProvider);
      final controller = StreamController<GoalDetail?>();

      Goal? latestGoal;
      List<GoalContribution>? latestContributions;
      var goalSeen = false;

      void emitIfReady() {
        if (!goalSeen || latestContributions == null) return;
        final goal = latestGoal;
        if (goal == null) {
          controller.add(null);
          return;
        }
        var saved = 0;
        for (final contribution in latestContributions!) {
          saved += contribution.amountMinor;
        }
        controller.add(
          GoalDetail(
            goal: goal,
            savedMinor: saved,
            contributions: latestContributions!,
          ),
        );
      }

      final goalSub = dao.watchGoalById(goalId).listen((goal) {
        latestGoal = goal;
        goalSeen = true;
        emitIfReady();
      });
      final contributionsSub = dao.watchContributions(goalId).listen((
        contributions,
      ) {
        latestContributions = contributions;
        emitIfReady();
      });

      ref.onDispose(() async {
        await goalSub.cancel();
        await contributionsSub.cancel();
        await controller.close();
      });

      return controller.stream;
    });

/// Everything one goal's detail screen needs, in one value.
@immutable
class GoalDetail {
  /// Creates the detail view.
  const new({
    required this.goal,
    required this.savedMinor,
    required this.contributions,
  });

  /// The goal row.
  final Goal goal;

  /// Signed sum of contributions in minor units of the goal's currency.
  final int savedMinor;

  /// Contribution history, newest date first.
  final List<GoalContribution> contributions;
}
