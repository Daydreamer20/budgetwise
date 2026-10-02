import 'package:budgetwise/features/ai/domain/anomaly_detector.dart';
import 'package:flutter_test/flutter_test.dart';

CategorySpendHistory _history({
  required List<int> baseline,
  required int current,
  String? categoryId = 'c1',
  String? categoryName = 'Groceries',
}) => CategorySpendHistory(
  categoryId: categoryId,
  categoryName: categoryName,
  currencyCode: 'PHP',
  baselineSpendMinor: baseline,
  currentSpendMinor: current,
);

void main() {
  group('detectAnomalies', () {
    test('flags spend more than 2σ above the baseline mean', () {
      // Mean 100000, σ ≈ 8165 (deviations −10000/0/+10000).
      final anomalies = detectAnomalies([
        _history(
          baseline: [90000, 100000, 110000],
          current: 120000, // +20000 ≈ +2.45σ
        ),
      ]);
      expect(anomalies, hasLength(1));
      final anomaly = anomalies.single;
      expect(anomaly.categoryName, 'Groceries');
      expect(anomaly.baselineMeanMinor, 100000);
      expect(anomaly.currentSpendMinor, 120000);
      expect(anomaly.stdDevMinor, 8164);
      expect(anomaly.hasZeroVariance, isFalse);
      // 2000000/816496 in bps of σ.
      expect(anomaly.sigmaBasisPoints, 24494);
      expect(anomaly.sigmaBasisPoints, greaterThan(20000));
    });

    test('does not flag spend within 2σ of the mean', () {
      final anomalies = detectAnomalies([
        _history(
          baseline: [90000, 100000, 110000],
          current: 110000, // +10000 ≈ +1.22σ
        ),
      ]);
      expect(anomalies, isEmpty);
    });

    test('the 2σ boundary is exclusive (exactly 2σ does not flag)', () {
      // σ ≈ 8164.97 minor: excess must be *strictly* greater than
      // 2 * 816496 hundredths = 16329.92 minor.
      final notFlagged = detectAnomalies([
        _history(baseline: [90000, 110000, 100000], current: 116329),
      ]);
      expect(notFlagged, isEmpty);
      final flagged = detectAnomalies([
        _history(baseline: [90000, 110000, 100000], current: 116330),
      ]);
      expect(flagged, hasLength(1));
    });

    test('fewer than 3 observed months → no verdict', () {
      final anomalies = detectAnomalies([
        _history(baseline: [1000, 1000], current: 1000000),
      ]);
      expect(anomalies, isEmpty);
    });

    test('empty baseline → no verdict (brand-new category)', () {
      final anomalies = detectAnomalies([
        _history(baseline: [], current: 50000),
      ]);
      expect(anomalies, isEmpty);
    });

    test('all-zero baseline → never flagged (no "usual" exists)', () {
      final anomalies = detectAnomalies([
        _history(baseline: [0, 0, 0, 0, 0, 0], current: 50000),
      ]);
      expect(anomalies, isEmpty);
    });

    test('zero variance: any increase above the identical mean flags', () {
      final flagged = detectAnomalies([
        _history(
          baseline: [1500000, 1500000, 1500000, 1500000, 1500000, 1500000],
          current: 1550000,
        ),
      ]);
      expect(flagged, hasLength(1));
      expect(flagged.single.hasZeroVariance, isTrue);
      expect(flagged.single.stdDevMinor, 0);
      expect(flagged.single.sigmaBasisPoints, isNull);
      expect(flagged.single.baselineMeanMinor, 1500000);
    });

    test('zero variance: at or below the mean does not flag', () {
      final baseline = [1500000, 1500000, 1500000];
      expect(
        detectAnomalies([_history(baseline: baseline, current: 1500000)]),
        isEmpty,
      );
      expect(
        detectAnomalies([_history(baseline: baseline, current: 1499999)]),
        isEmpty,
      );
    });

    test('spend below the mean never flags', () {
      final anomalies = detectAnomalies([
        _history(baseline: [90000, 100000, 110000], current: 10000),
      ]);
      expect(anomalies, isEmpty);
    });

    test('math is exact beyond 2^53 (integer-only, never double)', () {
      // 2^53+1: a double would round this; BigInt keeps it exact.
      // (Written as 2^53 + 1 so no unrepresentable literal appears.)
      const huge = 9007199254740992 + 1;
      final anomalies = detectAnomalies([
        _history(baseline: [huge, huge + 2, huge + 1], current: huge + 1002),
      ]);
      expect(anomalies, hasLength(1));
      // Mean is exactly (3*huge + 3)/3 — no precision loss.
      expect(anomalies.single.baselineMeanMinor, huge + 1);
    });

    test('truncated display stddev of 0 is not a flat baseline', () {
      // σ ≈ 0.81 minor units: stdDevMinor truncates to 0, but the
      // scaled stddev is nonzero, so sigma is still defined.
      const huge = 9007199254740992 + 1;
      final anomalies = detectAnomalies([
        _history(baseline: [huge - 1, huge + 1, huge], current: huge + 200),
      ]);
      expect(anomalies, hasLength(1));
      expect(anomalies.single.stdDevMinor, 0);
      expect(anomalies.single.hasZeroVariance, isFalse);
      expect(anomalies.single.sigmaBasisPoints, isNotNull);
    });

    test('sorts most notable first: flat baselines lead, then σ desc', () {
      final anomalies = detectAnomalies([
        _history(
          baseline: [90000, 100000, 110000],
          current: 120000, // ≈2.45σ
          categoryId: 'sigma',
          categoryName: 'Sigma',
        ),
        _history(
          baseline: [50000, 50000, 50000],
          current: 60000, // flat baseline → infinite σ
          categoryId: 'flat',
          categoryName: 'Flat',
        ),
        _history(
          baseline: [90000, 100000, 110000],
          current: 130000, // ≈3.67σ
          categoryId: 'bigger',
          categoryName: 'Bigger',
        ),
      ]);
      expect(anomalies.map((a) => a.categoryId).toList(), [
        'flat',
        'bigger',
        'sigma',
      ]);
    });

    test('uncategorized rows (null id/name) are handled', () {
      final anomalies = detectAnomalies([
        _history(
          baseline: [50000, 50000, 50000],
          current: 90000,
          categoryId: null,
          categoryName: null,
        ),
      ]);
      expect(anomalies, hasLength(1));
      expect(anomalies.single.categoryId, isNull);
    });

    test('a non-anomalous category does not affect others', () {
      final anomalies = detectAnomalies([
        _history(baseline: [100000, 100000, 100000], current: 100000),
        _history(
          baseline: [200000, 200000, 200000],
          current: 300000,
          categoryId: 'c2',
          categoryName: 'Spike',
        ),
      ]);
      expect(anomalies, hasLength(1));
      expect(anomalies.single.categoryId, 'c2');
    });
  });

  group('formatSigmaOneDecimal', () {
    test('formats basis points of σ with one decimal', () {
      expect(formatSigmaOneDecimal(24494), '2.4');
      expect(formatSigmaOneDecimal(20000), '2.0');
      expect(formatSigmaOneDecimal(23142), '2.3');
      expect(formatSigmaOneDecimal(100000), '10.0');
    });
  });
}
