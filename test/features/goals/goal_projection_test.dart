import 'package:budgetwise/features/goals/domain/goal_projection.dart';
import 'package:flutter_test/flutter_test.dart';

/// Hand-computed expectations (integer arithmetic only):
/// * required monthly = ceil(remaining × 304375 / (daysRemaining × 10000))
/// * pace = round-half-up(saved × 304375 / (elapsed × 10000))
/// * projected completion = today + ceil(remaining × 304375 / (pace × 10000))
void main() {
  GoalProjectionInput input({
    required int savedMinor,
    required int targetMinor,
    required DateTime startDate,
    required DateTime today,
    DateTime? targetDate,
  }) => GoalProjectionInput(
    savedMinor: savedMinor,
    targetMinor: targetMinor,
    startDate: startDate,
    today: today,
    targetDate: targetDate,
  );

  group('projectGoal', () {
    test('funded goal is on track with today as completion', () {
      final projection = projectGoal(
        input(
          savedMinor: 100000,
          targetMinor: 100000,
          startDate: DateTime(2026),
          today: DateTime(2026, 10),
          targetDate: DateTime(2026, 12, 31),
        ),
      );

      expect(projection.onTrack, isTrue);
      expect(projection.requiredMonthlyMinor, isNull);
      expect(projection.projectedCompletionDate, DateTime(2026, 10));
      expect(projection.daysRemaining, 91);
    });

    test('overfunded goal is on track', () {
      final projection = projectGoal(
        input(
          savedMinor: 120000,
          targetMinor: 100000,
          startDate: DateTime(2026),
          today: DateTime(2026, 10),
          targetDate: DateTime(2026, 12, 31),
        ),
      );

      expect(projection.onTrack, isTrue);
      expect(projection.projectedCompletionDate, DateTime(2026, 10));
    });

    test('on-track goal: pace meets the required monthly saving', () {
      // elapsed = 61 days → pace = round_half_up(60000×304375/610000)
      //   = 29939; daysRemaining = 92 → required = ceil(40000×304375/
      //   920000) = 13234; projected = 10-01 + ceil(40000×304375/
      //   (29939×10000)) = 10-01 + 41 = 11-11.
      final projection = projectGoal(
        input(
          savedMinor: 60000,
          targetMinor: 100000,
          startDate: DateTime(2026, 8),
          today: DateTime(2026, 10),
          targetDate: DateTime(2027),
        ),
      );

      expect(projection.actualPaceMonthlyMinor, 29939);
      expect(projection.requiredMonthlyMinor, 13234);
      expect(projection.onTrack, isTrue);
      expect(projection.projectedCompletionDate, DateTime(2026, 11, 11));
      expect(projection.daysRemaining, 92);
    });

    test('off-track goal: pace below the required monthly saving', () {
      // elapsed = 30 days → pace = round_half_up(10000×304375/300000)
      //   = 10146; daysRemaining = 91 → required = ceil(90000×304375/
      //   910000) = 30104.
      final projection = projectGoal(
        input(
          savedMinor: 10000,
          targetMinor: 100000,
          startDate: DateTime(2026, 9),
          today: DateTime(2026, 10),
          targetDate: DateTime(2026, 12, 31),
        ),
      );

      expect(projection.actualPaceMonthlyMinor, 10146);
      expect(projection.requiredMonthlyMinor, 30104);
      expect(projection.onTrack, isFalse);
    });

    test('no target date: no required saving, no verdict', () {
      // elapsed = 30 → pace = round_half_up(50000×304375/300000)
      //   = 50729; projected = 10-01 + ceil(50000×304375/(50729×10000))
      //   = 10-01 + 31 = 11-01.
      final projection = projectGoal(
        input(
          savedMinor: 50000,
          targetMinor: 100000,
          startDate: DateTime(2026, 9),
          today: DateTime(2026, 10),
        ),
      );

      expect(projection.requiredMonthlyMinor, isNull);
      expect(projection.onTrack, isNull);
      expect(projection.daysRemaining, isNull);
      expect(projection.actualPaceMonthlyMinor, 50729);
      expect(projection.projectedCompletionDate, DateTime(2026, 11));
    });

    test('zero days elapsed: pace unknown, no verdict, no projection', () {
      final projection = projectGoal(
        input(
          savedMinor: 10000,
          targetMinor: 100000,
          startDate: DateTime(2026, 10),
          today: DateTime(2026, 10),
          targetDate: DateTime(2026, 12, 31),
        ),
      );

      expect(projection.actualPaceMonthlyMinor, isNull);
      expect(projection.onTrack, isNull);
      expect(projection.projectedCompletionDate, isNull);
      // The required figure is still computable from the deadline.
      expect(projection.requiredMonthlyMinor, 30104);
    });

    test('past target date while unfunded: off track', () {
      final projection = projectGoal(
        input(
          savedMinor: 50000,
          targetMinor: 100000,
          startDate: DateTime(2026),
          today: DateTime(2026, 10),
          targetDate: DateTime(2026, 9),
        ),
      );

      expect(projection.daysRemaining, -30);
      expect(projection.onTrack, isFalse);
      expect(projection.requiredMonthlyMinor, isNull);
      // Pace still projects a completion: 10-01 + ceil(50000×304375/
      // (5575×10000)) = 10-01 + 273 = 2027-07-01.
      expect(projection.actualPaceMonthlyMinor, 5575);
      expect(projection.projectedCompletionDate, DateTime(2027, 7));
    });

    test('pace rounds half-up', () {
      // 10000×304375 / (2×10000) = 152187.5 → 152188.
      final projection = projectGoal(
        input(
          savedMinor: 10000,
          targetMinor: 1000000,
          startDate: DateTime(2026, 9, 29),
          today: DateTime(2026, 10),
        ),
      );

      expect(projection.actualPaceMonthlyMinor, 152188);
    });

    test('negative saved total gives a negative pace', () {
      final projection = projectGoal(
        input(
          savedMinor: -10000,
          targetMinor: 100000,
          startDate: DateTime(2026, 9),
          today: DateTime(2026, 10),
        ),
      );

      expect(projection.actualPaceMonthlyMinor, -10146);
      // A non-positive pace cannot project a completion.
      expect(projection.projectedCompletionDate, isNull);
    });

    test('dates are treated as date-only', () {
      final withTime = projectGoal(
        input(
          savedMinor: 60000,
          targetMinor: 100000,
          startDate: DateTime(2026, 8, 1, 15, 30),
          today: DateTime(2026, 10, 1, 8, 45),
          targetDate: DateTime(2027, 1, 1, 23, 59),
        ),
      );
      final dateOnly = projectGoal(
        input(
          savedMinor: 60000,
          targetMinor: 100000,
          startDate: DateTime(2026, 8),
          today: DateTime(2026, 10),
          targetDate: DateTime(2027),
        ),
      );

      expect(withTime.actualPaceMonthlyMinor, dateOnly.actualPaceMonthlyMinor);
      expect(
        withTime.projectedCompletionDate,
        dateOnly.projectedCompletionDate,
      );
    });
  });
}
