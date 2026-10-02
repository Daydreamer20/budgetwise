import 'package:meta/meta.dart';

/// Baseline window for anomaly detection: the N month-start-day months
/// immediately preceding the current month form a category's spend
/// baseline.
const int anomalyBaselineMonths = 6;

/// Minimum number of *observed* baseline months needed to form a
/// baseline. A category with fewer observed months gets no anomaly
/// verdict — there is not enough history to say what "usual" is.
///
/// An observed month is a baseline month in which the ledger had any
/// activity at all (any transaction type); unobserved months (before
/// the user started using the app) are dropped rather than treated as
/// zero-spend, so a fresh install never flags phantom anomalies.
const int anomalyMinHistoryMonths = 3;

/// Fixed-point scale for the standard-deviation math.
///
/// All statistics are computed in hundredths of a minor unit (SCALE =
/// 100): means, deviations, and the standard deviation are integers at
/// this scale, so no `double` ever appears — not even for the square
/// root (integer Newton iteration). Minor units are already integers,
/// so the only rounding is the final truncation back to minor units for
/// display, which never affects the flag decision.
const int _scale = 100;

/// A category's monthly expense totals for anomaly detection.
///
/// [baselineSpendMinor] holds one entry per *observed* baseline month,
/// oldest → newest. All money is integer minor units of a single
/// currency (callers filter to one currency; currencies are never
/// converted or mixed).
@immutable
class CategorySpendHistory {
  /// Creates a category's spend history.
  const new({
    required this.categoryId,
    required this.categoryName,
    required this.currencyCode,
    required this.baselineSpendMinor,
    required this.currentSpendMinor,
  });

  /// Category id; null for uncategorized transactions.
  final String? categoryId;

  /// Category name; null for uncategorized transactions.
  final String? categoryName;

  /// ISO 4217 currency code of every amount.
  final String currencyCode;

  /// Baseline spend per observed month, oldest → newest, minor units.
  final List<int> baselineSpendMinor;

  /// The current month's spend, minor units.
  final int currentSpendMinor;
}

/// One anomalous category: this month's spend is far above its baseline.
@immutable
class SpendingAnomaly {
  /// Creates an anomaly record.
  const new({
    required this.categoryId,
    required this.categoryName,
    required this.currencyCode,
    required this.currentSpendMinor,
    required this.baselineMeanMinor,
    required this.stdDevMinor,
    required this.sigmaBasisPoints,
    required this.hasZeroVariance,
  });

  /// Category id; null for uncategorized transactions.
  final String? categoryId;

  /// Category name; null for uncategorized transactions.
  final String? categoryName;

  /// ISO 4217 currency code of every amount.
  final String currencyCode;

  /// This month's spend, minor units.
  final int currentSpendMinor;

  /// Baseline mean, minor units (truncated from the fixed-point mean).
  final int baselineMeanMinor;

  /// Population standard deviation of the baseline, minor units
  /// (truncated). Zero when every observed baseline month spent
  /// exactly the same amount.
  final int stdDevMinor;

  /// `(current − mean)` in basis points of σ (10000 = 1σ). Null for a
  /// zero-variance baseline, where σ is 0 and the ratio is undefined —
  /// the anomaly is still notable (see [hasZeroVariance]).
  final int? sigmaBasisPoints;

  /// Whether every observed baseline month spent exactly the same
  /// amount (true zero variance). Any increase above such a baseline is
  /// notable: there is no normal wobble, so even a small rise is a
  /// genuine change.
  ///
  /// This is deliberately distinct from [stdDevMinor] truncating to 0:
  /// a baseline with σ < 1 minor unit still has a defined (if silly)
  /// σ, while a zero-variance baseline has none.
  final bool hasZeroVariance;
}

/// Flags the categories whose current-month spend is anomalous.
///
/// A category is flagged when its current spend exceeds
/// `mean + 2σ` of its baseline months. Only *upside* deviations flag —
/// spending less than usual is never an anomaly.
///
/// Edge cases (all documented policy):
/// - Fewer than [anomalyMinHistoryMonths] observed baseline months →
///   no verdict (skipped, never flagged).
/// - All-zero baseline (mean 0) → never flagged. A category that never
///   spent has no "usual" to deviate from; the first spend is adoption,
///   not an anomaly.
/// - Zero variance with a positive mean (every observed month
///   identical) → any increase above the mean flags. With no normal
///   wobble, any rise is a genuine change. `sigmaBasisPoints` is null
///   for these (σ = 0 makes the ratio undefined); callers render the
///   "usually {usual}" template instead of "{sigma}σ".
/// - Current spend at or below the mean → never flagged.
///
/// Results are sorted most-notable-first: flat-baseline anomalies
/// (conceptually infinite σ) first, then by σ descending.
///
/// All math is integer-only (see [_scale]); [BigInt] intermediates keep
/// it exact even for amounts far beyond 2^53.
List<SpendingAnomaly> detectAnomalies(
  List<CategorySpendHistory> histories, {
  int minHistoryMonths = anomalyMinHistoryMonths,
}) {
  final anomalies = <SpendingAnomaly>[];
  for (final history in histories) {
    final baseline = history.baselineSpendMinor;
    if (baseline.length < minHistoryMonths) continue;

    final n = BigInt.from(baseline.length);
    final sum = baseline.fold<BigInt>(
      BigInt.zero,
      (acc, x) => acc + BigInt.from(x),
    );
    // Mean in hundredths of a minor unit (truncated, non-negative).
    final meanScaled = sum * BigInt.from(_scale) ~/ n;
    // All-zero baseline: no "usual" exists — never an anomaly.
    if (meanScaled == BigInt.zero) continue;

    // Population variance in (hundredths of a minor unit)^2.
    var varianceScaled = BigInt.zero;
    for (final x in baseline) {
      final dev = BigInt.from(x) * BigInt.from(_scale) - meanScaled;
      varianceScaled += dev * dev;
    }
    varianceScaled ~/= n;
    final stdDevScaled = _isqrt(varianceScaled);

    final currentScaled =
        BigInt.from(history.currentSpendMinor) * BigInt.from(_scale);
    final excess = currentScaled - meanScaled;
    if (excess <= BigInt.zero) continue; // at or below the mean: not upside.

    if (stdDevScaled == 0) {
      // Flat baseline: any increase above the identical mean is notable.
      anomalies.add(
        SpendingAnomaly(
          categoryId: history.categoryId,
          categoryName: history.categoryName,
          currencyCode: history.currencyCode,
          currentSpendMinor: history.currentSpendMinor,
          baselineMeanMinor: (meanScaled ~/ BigInt.from(_scale)).toInt(),
          stdDevMinor: 0,
          sigmaBasisPoints: null,
          hasZeroVariance: true,
        ),
      );
      continue;
    }

    // 2σ rule, still in hundredths: excess > 2 * stdDev.
    if (excess > BigInt.from(2 * stdDevScaled)) {
      anomalies.add(
        SpendingAnomaly(
          categoryId: history.categoryId,
          categoryName: history.categoryName,
          currencyCode: history.currencyCode,
          currentSpendMinor: history.currentSpendMinor,
          baselineMeanMinor: (meanScaled ~/ BigInt.from(_scale)).toInt(),
          stdDevMinor: stdDevScaled ~/ _scale,
          // (excess / stdDev) in basis points of σ.
          sigmaBasisPoints:
              ((excess * BigInt.from(10000)) ~/ BigInt.from(stdDevScaled))
                  .toInt(),
          hasZeroVariance: false,
        ),
      );
    }
  }
  // Most notable first: flat baselines (infinite σ) lead, then σ desc.
  anomalies.sort((a, b) {
    final sa = a.sigmaBasisPoints;
    final sb = b.sigmaBasisPoints;
    if (sa == null && sb == null) {
      return b.currentSpendMinor.compareTo(a.currentSpendMinor);
    }
    if (sa == null) return -1;
    if (sb == null) return 1;
    return sb.compareTo(sa);
  });
  return anomalies;
}

/// Formats σ in basis points as a one-decimal string (e.g. 23142 →
/// "2.3"). Pure string math — no doubles, locale-independent.
String formatSigmaOneDecimal(int sigmaBasisPoints) {
  final whole = sigmaBasisPoints ~/ 10000;
  final frac = (sigmaBasisPoints.remainder(10000).abs()) ~/ 1000;
  return '$whole.$frac';
}

/// Integer square root (floor) of a non-negative [BigInt], via Newton
/// iteration. Exact — no floating point anywhere.
int _isqrt(BigInt n) {
  if (n <= BigInt.zero) return 0;
  var x = BigInt.one << ((n.bitLength + 1) ~/ 2);
  while (true) {
    final y = (x + n ~/ x) >> 1;
    if (y >= x) {
      // Defensive clamp: real spend figures keep this far below 2^62,
      // but a corrupt input must not overflow the int conversion.
      const limit = 1 << 62;
      return x >= BigInt.from(limit) ? limit - 1 : x.toInt();
    }
    x = y;
  }
}
