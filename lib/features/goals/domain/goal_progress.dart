import 'package:meta/meta.dart';

/// Milestone percents that fire goal milestone notifications (PLAN.md G4),
/// in basis points (10000 = 100%).
const List<int> goalMilestoneBasisPoints = <int>[2500, 5000, 7500, 10000];

/// Progress of a goal in basis points (10000 = 100%).
///
/// Integer math end-to-end (`BigInt` intermediates, truncation toward
/// zero): the saved total can be large and the target tiny, so the naive
/// `int` multiplication could overflow. Values above 10000 mean the goal
/// is overfunded — callers clamp for drawing, never for the value itself.
/// Returns 0 for a non-positive target (defensive; the service rejects
/// those before they are stored).
int goalProgressBasisPoints({
  required int savedMinor,
  required int targetMinor,
}) {
  if (targetMinor <= 0) {
    return 0;
  }
  return (BigInt.from(savedMinor) *
          BigInt.from(10000) ~/
          BigInt.from(targetMinor))
      .toInt();
}

/// The milestones newly crossed by a goal, ascending.
///
/// A milestone is crossed when `savedMinor / targetMinor` reaches its
/// basis-point fraction, computed without doubles. Milestones in
/// [alreadyFired] are never returned again — a withdrawal below a
/// milestone does not "un-fire" it, and re-crossing does not re-fire
/// (see DECISIONS.md). A single evaluation can return several milestones
/// at once (e.g. one large contribution jumping 0% → 100%).
List<int> newlyCrossedMilestones({
  required int savedMinor,
  required int targetMinor,
  required Set<int> alreadyFired,
}) {
  if (targetMinor <= 0) {
    return const <int>[];
  }
  final scaled = BigInt.from(savedMinor) * BigInt.from(10000);
  final target = BigInt.from(targetMinor);
  final crossed = <int>[];
  for (final basisPoints in goalMilestoneBasisPoints) {
    if (alreadyFired.contains(basisPoints)) {
      continue;
    }
    if (scaled >= BigInt.from(basisPoints) * target) {
      crossed.add(basisPoints);
    }
  }
  return crossed;
}

/// A goal milestone crossing, carried from the milestone tracker to the
/// notification scheduler.
@immutable
class GoalMilestoneEvent {
  /// Creates a milestone event.
  const new({
    required this.goalId,
    required this.goalName,
    required this.milestoneBps,
  });

  /// The goal that crossed the milestone.
  final String goalId;

  /// The goal's name at evaluation time (for the notification body).
  final String goalName;

  /// The crossed milestone in basis points (one of
  /// [goalMilestoneBasisPoints]).
  final int milestoneBps;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GoalMilestoneEvent &&
          goalId == other.goalId &&
          milestoneBps == other.milestoneBps;

  @override
  int get hashCode => Object.hash(goalId, milestoneBps);

  @override
  String toString() =>
      'GoalMilestoneEvent(goalId: $goalId, milestoneBps: $milestoneBps)';
}
