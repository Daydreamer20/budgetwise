import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/ai/domain/monthly_summary.dart';
import 'package:flutter_test/flutter_test.dart';

MonthlySummaryData? _summarize({
  required List<int> baseline,
  required int current,
}) => buildMonthlySummary(
  month: monthlyPeriod(DateTime(2026, 10, 15)),
  currencyCode: 'PHP',
  baselineMonthlyTotals: baseline,
  currentTotalMinor: current,
);

void main() {
  group('buildMonthlySummary', () {
    test('more: reports the half-up percent above the average', () {
      final s = _summarize(
        baseline: [90000, 90000, 90000, 90000, 90000, 90000],
        current: 120000,
      )!;
      expect(s.direction, SummaryDirection.more);
      expect(s.averageMinor, 90000);
      expect(s.totalMinor, 120000);
      expect(s.baselineMonthCount, 6);
      // 30000/90000 = 33.33…% → 33.
      expect(s.changePercent, 33);
    });

    test('less: reports the half-up percent below the average', () {
      final s = _summarize(
        baseline: [90000, 90000, 90000, 90000, 90000, 90000],
        current: 60000,
      )!;
      expect(s.direction, SummaryDirection.less);
      expect(s.changePercent, 33);
    });

    test('percent rounds half-up', () {
      // 6500/100000 = 6.5% → 7.
      final s = _summarize(
        baseline: [100000, 100000, 100000],
        current: 106500,
      )!;
      expect(s.direction, SummaryDirection.more);
      expect(s.changePercent, 7);
    });

    test('same: within ±5% of the average', () {
      final s = _summarize(baseline: [90000, 90000, 90000], current: 92000)!;
      expect(s.direction, SummaryDirection.same);
      expect(s.changePercent, 0);
    });

    test('same: the 5% band edge is inclusive', () {
      // |4500| * 100 == 90000 * 5 → same.
      final atEdge = _summarize(
        baseline: [90000, 90000, 90000],
        current: 94500,
      )!;
      expect(atEdge.direction, SummaryDirection.same);
      // One minor unit past the edge → more.
      final pastEdge = _summarize(
        baseline: [90000, 90000, 90000],
        current: 94501,
      )!;
      expect(pastEdge.direction, SummaryDirection.more);
      expect(pastEdge.changePercent, 5);
    });

    test('noBaseline: zero baseline mean has no average to compare', () {
      final s = _summarize(baseline: [0, 0, 0, 0, 0, 0], current: 5000)!;
      expect(s.direction, SummaryDirection.noBaseline);
      expect(s.averageMinor, 0);
      expect(s.changePercent, 0);
    });

    test('noBaseline: zero spend on a zero baseline', () {
      final s = _summarize(baseline: [0, 0, 0], current: 0)!;
      expect(s.direction, SummaryDirection.noBaseline);
    });

    test('fewer than 3 observed months → null (not enough history)', () {
      expect(_summarize(baseline: [90000, 90000], current: 120000), isNull);
      expect(_summarize(baseline: [], current: 120000), isNull);
    });

    test('exactly 3 observed months is enough', () {
      final s = _summarize(baseline: [90000, 90000, 90000], current: 120000)!;
      expect(s.direction, SummaryDirection.more);
      expect(s.baselineMonthCount, 3);
    });

    test('average truncates (integer minor units)', () {
      final s = _summarize(baseline: [100001, 100000, 100000], current: 0)!;
      expect(s.averageMinor, 100000);
      expect(s.direction, SummaryDirection.less);
      expect(s.changePercent, 100);
    });
  });
}
