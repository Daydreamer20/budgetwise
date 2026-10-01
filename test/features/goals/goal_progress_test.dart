import 'package:budgetwise/features/goals/domain/goal_progress.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('goalProgressBasisPoints', () {
    test('computes exact basis points', () {
      expect(
        goalProgressBasisPoints(savedMinor: 25000, targetMinor: 100000),
        2500,
      );
      expect(
        goalProgressBasisPoints(savedMinor: 100000, targetMinor: 100000),
        10000,
      );
    });

    test('truncates rather than rounding', () {
      // 1/3 of target = 3333.33…bp → 3333.
      expect(
        goalProgressBasisPoints(savedMinor: 10000, targetMinor: 30000),
        3333,
      );
    });

    test('overfunded goals report above 10000', () {
      expect(
        goalProgressBasisPoints(savedMinor: 150000, targetMinor: 100000),
        15000,
      );
    });

    test('zero saved reports zero', () {
      expect(goalProgressBasisPoints(savedMinor: 0, targetMinor: 100000), 0);
    });

    test('non-positive target is defensive zero', () {
      expect(goalProgressBasisPoints(savedMinor: 5000, targetMinor: 0), 0);
    });
  });

  group('newlyCrossedMilestones', () {
    test('fires the crossed milestone', () {
      expect(
        newlyCrossedMilestones(
          savedMinor: 25000,
          targetMinor: 100000,
          alreadyFired: const {},
        ),
        [2500],
      );
    });

    test('a single jump can cross several milestones at once', () {
      expect(
        newlyCrossedMilestones(
          savedMinor: 100000,
          targetMinor: 100000,
          alreadyFired: const {},
        ),
        [2500, 5000, 7500, 10000],
      );
    });

    test('already-fired milestones never re-fire', () {
      expect(
        newlyCrossedMilestones(
          savedMinor: 100000,
          targetMinor: 100000,
          alreadyFired: const {2500, 5000, 7500, 10000},
        ),
        isEmpty,
      );
    });

    test('a withdrawal below a milestone does not un-fire it', () {
      // Saved fell back under 50%, but 2500 and 5000 stay fired: the
      // fired-set is append-only, so nothing new fires here.
      expect(
        newlyCrossedMilestones(
          savedMinor: 40000,
          targetMinor: 100000,
          alreadyFired: const {2500, 5000},
        ),
        isEmpty,
      );
    });

    test('milestone fires exactly at the boundary', () {
      expect(
        newlyCrossedMilestones(
          savedMinor: 25000,
          targetMinor: 100000,
          alreadyFired: const {},
        ),
        [2500],
      );
      expect(
        newlyCrossedMilestones(
          savedMinor: 24999,
          targetMinor: 100000,
          alreadyFired: const {},
        ),
        isEmpty,
      );
    });

    test('overfunded counts as crossing 100%', () {
      expect(
        newlyCrossedMilestones(
          savedMinor: 150000,
          targetMinor: 100000,
          alreadyFired: const {2500, 5000, 7500},
        ),
        [10000],
      );
    });

    test('non-positive target crosses nothing', () {
      expect(
        newlyCrossedMilestones(
          savedMinor: 5000,
          targetMinor: 0,
          alreadyFired: const {},
        ),
        isEmpty,
      );
    });
  });

  group('GoalMilestoneEvent', () {
    test('equality is on goal id and milestone only', () {
      expect(
        const GoalMilestoneEvent(
          goalId: 'g1',
          goalName: 'A',
          milestoneBps: 5000,
        ),
        const GoalMilestoneEvent(
          goalId: 'g1',
          goalName: 'Renamed',
          milestoneBps: 5000,
        ),
      );
      expect(
        const GoalMilestoneEvent(
          goalId: 'g1',
          goalName: 'A',
          milestoneBps: 5000,
        ),
        isNot(
          const GoalMilestoneEvent(
            goalId: 'g1',
            goalName: 'A',
            milestoneBps: 7500,
          ),
        ),
      );
    });
  });
}
