import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/goals.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:drift/drift.dart';
import 'package:meta/meta.dart';
import 'package:uuid/uuid.dart';

part 'goals_dao.g.dart';

/// A goal with its derived saved total.
///
/// [savedMinor] is the signed sum of the goal's contributions in minor
/// units of the goal's currency (positive = net contributed). Completion
/// is derived by callers (`savedMinor >= goal.targetAmountMinor`).
@immutable
class GoalWithSaved {
  /// Creates a goal-with-saved-total view.
  const new({required this.goal, required this.savedMinor});

  /// The goal row.
  final Goal goal;

  /// Signed sum of contributions in minor units of the goal's currency.
  final int savedMinor;
}

/// Data access for [Goals] and [GoalContributions]: reactive streams plus
/// CRUD.
///
/// Rows are written through the goals service (Phase 5, Task 2), which
/// validates the draft (positive target, supported currency, linked
/// account/transaction existence and currency match) before calling here;
/// the DAO itself does no domain validation.
@DriftAccessor(tables: [Goals, GoalContributions])
class GoalsDao extends DatabaseAccessor<AppDatabase> with _$GoalsDaoMixin {
  /// Creates the DAO on the given database.
  new(super.attachedDatabase);

  /// Watches goals, newest first.
  ///
  /// Archived goals are excluded unless [includeArchived] is true.
  /// Ties on [Goals.createdAt] (second precision from the database
  /// clock) break by name so the order is always deterministic.
  Stream<List<Goal>> watchGoals({bool includeArchived = false}) {
    final query = select(goals)
      ..orderBy([
        (g) => OrderingTerm.desc(g.createdAt),
        (g) => OrderingTerm.asc(g.name),
      ])
      ..where((g) {
        if (includeArchived) return const Constant(true);
        return g.isArchived.equals(false);
      });
    return query.watch();
  }

  /// One-shot fetch of goals ordered like [watchGoals].
  Future<List<Goal>> getGoals({bool includeArchived = false}) {
    final query = select(goals)
      ..orderBy([
        (g) => OrderingTerm.desc(g.createdAt),
        (g) => OrderingTerm.asc(g.name),
      ])
      ..where((g) {
        if (includeArchived) return const Constant(true);
        return g.isArchived.equals(false);
      });
    return query.get();
  }

  /// Watches the goal with [id]; emits null when it does not exist.
  Stream<Goal?> watchGoalById(String id) {
    return (select(goals)..where((g) => g.id.equals(id))).watchSingleOrNull();
  }

  /// One-shot fetch of the goal with [id]; null when it does not exist.
  Future<Goal?> getGoal(String id) {
    return (select(goals)..where((g) => g.id.equals(id))).getSingleOrNull();
  }

  /// Watches every goal with its derived saved total, newest goal first.
  ///
  /// The saved total is the signed sum of the goal's contributions,
  /// computed in SQL (`SUM` over a left join); goals with no
  /// contributions read 0. Archived goals are excluded unless
  /// [includeArchived] is true.
  Stream<List<GoalWithSaved>> watchGoalsWithSaved({
    bool includeArchived = false,
  }) {
    final savedSum = goalContributions.amountMinor.sum();
    final query = selectOnly(goals)
      ..addColumns([...goals.$columns, savedSum])
      ..join([
        leftOuterJoin(
          goalContributions,
          goalContributions.goalId.equalsExp(goals.id),
          useColumns: false,
        ),
      ])
      ..where(
        includeArchived ? const Constant(true) : goals.isArchived.equals(false),
      )
      ..groupBy([goals.id])
      ..orderBy([
        OrderingTerm.desc(goals.createdAt),
        OrderingTerm.asc(goals.name),
      ]);
    // Note: `row.readTable(goals)` is not supported on a selectOnly query,
    // so the Goal row is rebuilt column by column (grouping is by the
    // primary key, so every column is functionally dependent and exact).
    return query.map((row) {
      return GoalWithSaved(
        goal: Goal(
          id: row.read(goals.id)!,
          name: row.read(goals.name)!,
          targetAmountMinor: row.read(goals.targetAmountMinor)!,
          currencyCode: row.read(goals.currencyCode)!,
          targetDate: row.read(goals.targetDate),
          linkedAccountId: row.read(goals.linkedAccountId),
          icon: row.read(goals.icon),
          color: row.read(goals.color),
          isArchived: row.read(goals.isArchived)!,
          createdAt: row.read(goals.createdAt)!,
          updatedAt: row.read(goals.updatedAt)!,
        ),
        savedMinor: row.read(savedSum) ?? 0,
      );
    }).watch();
  }

  /// Inserts a goal row and returns its generated UUID.
  ///
  /// Callers must validate the draft first (the goals service does).
  Future<String> createGoal({
    required String name,
    required int targetAmountMinor,
    required String currencyCode,
    DateTime? targetDate,
    String? linkedAccountId,
    String? icon,
    String? color,
    bool isArchived = false,
  }) async {
    final id = const Uuid().v4();
    await into(goals).insert(
      GoalsCompanion.insert(
        id: id,
        name: name,
        targetAmountMinor: targetAmountMinor,
        currencyCode: currencyCode,
        targetDate: Value(targetDate),
        linkedAccountId: Value(linkedAccountId),
        icon: Value(icon),
        color: Value(color),
        isArchived: Value(isArchived),
      ),
    );
    return id;
  }

  /// Rewrites the goal with [id] from [companion].
  ///
  /// [Goals.updatedAt] is always refreshed to now.
  Future<void> updateGoal(String id, GoalsCompanion companion) async {
    await (update(goals)..where((g) => g.id.equals(id))).write(
      companion.copyWith(updatedAt: Value(DateTime.now())),
    );
  }

  /// Archives or unarchives the goal with [id].
  Future<void> setGoalArchived(String id, {required bool archived}) async {
    await (update(goals)..where((g) => g.id.equals(id))).write(
      GoalsCompanion(
        isArchived: Value(archived),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Hard-deletes the goal with [id] and all of its contributions in one
  /// transaction.
  Future<void> deleteGoal(String id) async {
    await transaction(() async {
      await (delete(goalContributions)..where((c) => c.goalId.equals(id))).go();
      await (delete(goals)..where((g) => g.id.equals(id))).go();
    });
  }

  /// Watches the contributions of [goalId], newest date first.
  Stream<List<GoalContribution>> watchContributions(String goalId) {
    final query = select(goalContributions)
      ..where((c) => c.goalId.equals(goalId))
      ..orderBy([
        (c) => OrderingTerm.desc(c.date),
        (c) => OrderingTerm.desc(c.createdAt),
      ]);
    return query.watch();
  }

  /// One-shot fetch of the contributions of [goalId], ordered like
  /// [watchContributions].
  Future<List<GoalContribution>> getContributions(String goalId) {
    final query = select(goalContributions)
      ..where((c) => c.goalId.equals(goalId))
      ..orderBy([
        (c) => OrderingTerm.desc(c.date),
        (c) => OrderingTerm.desc(c.createdAt),
      ]);
    return query.get();
  }

  /// One-shot fetch of the contribution with [id]; null when missing.
  Future<GoalContribution?> getContribution(String id) {
    return (select(
      goalContributions,
    )..where((c) => c.id.equals(id))).getSingleOrNull();
  }

  /// Inserts a contribution and returns its generated UUID.
  ///
  /// [amountMinor] is signed: positive = contribution, negative =
  /// withdrawal (see DECISIONS.md). [date]'s time component is stripped.
  /// Callers must validate the draft first (the goals service does).
  Future<String> addContribution({
    required String goalId,
    required int amountMinor,
    required DateTime date,
    String? note,
    String? linkedTransactionId,
  }) async {
    final id = const Uuid().v4();
    await into(goalContributions).insert(
      GoalContributionsCompanion.insert(
        id: id,
        goalId: goalId,
        amountMinor: amountMinor,
        date: dateOnly(date),
        note: Value(note),
        linkedTransactionId: Value(linkedTransactionId),
      ),
    );
    return id;
  }

  /// Rewrites the contribution with [id] from [companion].
  Future<void> updateContribution(
    String id,
    GoalContributionsCompanion companion,
  ) async {
    await (update(
      goalContributions,
    )..where((c) => c.id.equals(id))).write(companion);
  }

  /// Hard-deletes the contribution with [id].
  Future<void> deleteContribution(String id) async {
    await (delete(goalContributions)..where((c) => c.id.equals(id))).go();
  }

  /// Detaches every contribution linked to [transactionId].
  ///
  /// This is the graceful-detach mechanism for the Phase 5 acceptance
  /// criterion: when a linked transaction is edited or soft-deleted, the
  /// goals feature calls this so the contribution survives as a manual
  /// entry instead of dangling (see DECISIONS.md).
  Future<void> detachTransaction(String transactionId) async {
    await (update(
      goalContributions,
    )..where((c) => c.linkedTransactionId.equals(transactionId))).write(
      const GoalContributionsCompanion(linkedTransactionId: Value(null)),
    );
  }
}
