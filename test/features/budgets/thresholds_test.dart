import 'package:budgetwise/features/budgets/domain/thresholds.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseAlertThresholdsToBps', () {
    test('null and blank JSON yield no thresholds', () {
      expect(parseAlertThresholdsToBps(null), isEmpty);
      expect(parseAlertThresholdsToBps(''), isEmpty);
    });

    test('converts decimal strings exactly to basis points', () {
      expect(parseAlertThresholdsToBps('["0.5","0.8","1.0"]'), [
        5000,
        8000,
        10000,
      ]);
      expect(parseAlertThresholdsToBps('["0.05"]'), [500]);
      expect(parseAlertThresholdsToBps('["1"]'), [10000]);
      expect(parseAlertThresholdsToBps('["0.0001"]'), [1]);
    });

    test('rounds sub-basis-point fractions half-up, no doubles', () {
      // 0.85755 * 10000 = 8575.5 -> 8576; 0.85754 * 10000 = 8575.4 -> 8575.
      expect(parseAlertThresholdsToBps('["0.85755"]'), [8576]);
      expect(parseAlertThresholdsToBps('["0.85754"]'), [8575]);
      // Half a basis point rounds up; below half rounds to nothing.
      expect(parseAlertThresholdsToBps('["0.00005"]'), [1]);
      expect(parseAlertThresholdsToBps('["0.00004"]'), isEmpty);
    });

    test('sorts ascending and dedupes', () {
      expect(parseAlertThresholdsToBps('["0.8","0.5","0.80","1.0"]'), [
        5000,
        8000,
        10000,
      ]);
    });

    test('invalid JSON and non-list payloads yield no thresholds', () {
      expect(parseAlertThresholdsToBps('not json'), isEmpty);
      expect(parseAlertThresholdsToBps('{"a": 1}'), isEmpty);
      expect(parseAlertThresholdsToBps('"0.8"'), isEmpty);
      expect(parseAlertThresholdsToBps('[0.8]'), [8000]);
    });

    test('invalid entries are skipped without failing the valid ones', () {
      expect(parseAlertThresholdsToBps('["abc"]'), isEmpty);
      // Out of the (0, 1] range: zero, above one, negative, empty.
      expect(parseAlertThresholdsToBps('["0","1.5","-0.5",""]'), isEmpty);
      expect(parseAlertThresholdsToBps('["0.8","nope","2"]'), [8000]);
    });
  });

  group('newlyCrossedThresholds', () {
    test('landing exactly on the threshold counts as crossed', () {
      expect(
        newlyCrossedThresholds(
          thresholdsBps: [8000],
          previousBps: 0,
          currentBps: 8000,
        ),
        [8000],
      );
    });

    test('two thresholds crossed in one jump both fire, ascending', () {
      expect(
        newlyCrossedThresholds(
          thresholdsBps: [8000, 5000],
          previousBps: 0,
          currentBps: 9500,
        ),
        [5000, 8000],
      );
    });

    test('already-passed thresholds do not fire again', () {
      expect(
        newlyCrossedThresholds(
          thresholdsBps: [5000, 8000],
          previousBps: 8000,
          currentBps: 9000,
        ),
        isEmpty,
      );
    });

    test('downward movement never fires', () {
      expect(
        newlyCrossedThresholds(
          thresholdsBps: [5000, 8000],
          previousBps: 9000,
          currentBps: 4000,
        ),
        isEmpty,
      );
      expect(
        newlyCrossedThresholds(
          thresholdsBps: [8000],
          previousBps: 9000,
          currentBps: 9000,
        ),
        isEmpty,
      );
    });

    test('no movement fires nothing', () {
      expect(
        newlyCrossedThresholds(
          thresholdsBps: [8000],
          previousBps: 0,
          currentBps: 0,
        ),
        isEmpty,
      );
    });
  });

  group('ThresholdTracker', () {
    const periodStart = '2026-10';

    List<ThresholdEvent> evaluate(
      ThresholdTracker tracker, {
      required int percentUsedBps,
      String periodStartMonth = periodStart,
      String? thresholdsJson = '["0.8"]',
    }) {
      return tracker.evaluate(
        budgetId: 'b1',
        budgetName: 'Groceries',
        alertThresholdsJson: thresholdsJson,
        percentUsedBps: percentUsedBps,
        periodStart: DateTime.parse('$periodStartMonth-01'),
      );
    }

    test('crosses once; later transactions do not re-fire', () {
      final tracker = ThresholdTracker();
      expect(evaluate(tracker, percentUsedBps: 0), isEmpty);

      final events = evaluate(tracker, percentUsedBps: 8000);
      expect(events, hasLength(1));
      final event = events.single;
      expect(event.budgetId, 'b1');
      expect(event.budgetName, 'Groceries');
      expect(event.thresholdBps, 8000);
      expect(event.percentUsedBps, 8000);

      // Another expense in the same period: no second banner.
      expect(evaluate(tracker, percentUsedBps: 9000), isEmpty);
    });

    test('downward then back up does not re-fire', () {
      final tracker = ThresholdTracker();
      expect(evaluate(tracker, percentUsedBps: 8500), hasLength(1));
      // Refund / deleted transaction: downward never fires.
      expect(evaluate(tracker, percentUsedBps: 4000), isEmpty);
      // Back above 80%: the threshold already fired this period.
      expect(evaluate(tracker, percentUsedBps: 8500), isEmpty);
    });

    test('two thresholds in one jump fire both, once', () {
      final tracker = ThresholdTracker();
      final events = evaluate(
        tracker,
        percentUsedBps: 9500,
        thresholdsJson: '["0.5","0.8"]',
      );
      expect(events.map((e) => e.thresholdBps).toList(), [5000, 8000]);
      expect(evaluate(tracker, percentUsedBps: 9600), isEmpty);
    });

    test('period rollover resets the fired set', () {
      final tracker = ThresholdTracker();
      expect(evaluate(tracker, percentUsedBps: 8500), hasLength(1));
      expect(evaluate(tracker, percentUsedBps: 9000), isEmpty);

      // New period: the 80% threshold may fire again.
      expect(
        evaluate(tracker, percentUsedBps: 0, periodStartMonth: '2026-11'),
        isEmpty,
      );
      final rolled = evaluate(
        tracker,
        percentUsedBps: 8000,
        periodStartMonth: '2026-11',
      );
      expect(rolled, hasLength(1));
      expect(rolled.single.periodStart, DateTime(2026, 11));
    });

    test('missing or invalid thresholds JSON never fires', () {
      final tracker = ThresholdTracker();
      expect(
        evaluate(tracker, percentUsedBps: 9500, thresholdsJson: null),
        isEmpty,
      );
      expect(
        evaluate(tracker, percentUsedBps: 9500, thresholdsJson: 'garbage'),
        isEmpty,
      );
      expect(
        evaluate(tracker, percentUsedBps: 9500, thresholdsJson: '["9"]'),
        isEmpty,
      );
    });

    test('tracks budgets independently', () {
      final tracker = ThresholdTracker();
      final event = tracker.evaluate(
        budgetId: 'b2',
        budgetName: 'Fuel',
        alertThresholdsJson: '["0.5"]',
        percentUsedBps: 6000,
        periodStart: DateTime(2026, 10),
      );
      expect(event, hasLength(1));
      expect(event.single.budgetId, 'b2');
      // b1 never evaluated: no cross-contamination of the fired sets.
      expect(evaluate(tracker, percentUsedBps: 6000), isEmpty);
    });
  });
}
