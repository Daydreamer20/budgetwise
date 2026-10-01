import 'dart:convert';

import 'package:meta/meta.dart';

/// An alert threshold crossed by a budget inside one of its periods.
///
/// Emitted once per (budget, period, threshold): the [ThresholdTracker]
/// dedupes, so later transactions in the same period never re-fire.
@immutable
class ThresholdEvent {
  /// Creates the event.
  const new({
    required this.budgetId,
    required this.budgetName,
    required this.thresholdBps,
    required this.percentUsedBps,
    required this.periodStart,
  });

  /// The budget that crossed the threshold.
  final String budgetId;

  /// The budget's display name; null means "unnamed budget" — the UI
  /// falls back to the localized `budgetUnnamed` string.
  final String? budgetName;

  /// The crossed threshold in basis points (10000 = 100%).
  final int thresholdBps;

  /// Percent-used in basis points when the threshold was crossed.
  final int percentUsedBps;

  /// First day of the budget period the crossing happened in.
  final DateTime periodStart;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ThresholdEvent &&
          other.budgetId == budgetId &&
          other.thresholdBps == thresholdBps &&
          other.periodStart == periodStart;

  @override
  int get hashCode => Object.hash(budgetId, thresholdBps, periodStart);

  @override
  String toString() =>
      'ThresholdEvent($budgetId crossed $thresholdBps bps '
      'at $percentUsedBps bps)';
}

/// Decimal strings accepted as alert thresholds: the (0, 1] rule from
/// Task 1, kept as a string rule so parsing never touches a double.
final RegExp _thresholdPattern = RegExp(r'^(\d+)(?:\.(\d+))?$');

/// Parses a `Budgets.alertThresholdsJson` value into sorted,
/// de-duplicated basis points.
///
/// The conversion is exact integer math (no doubles): values with more
/// than four decimal places round half-up to the nearest basis point.
/// Invalid JSON, a non-list payload, or invalid entries yield no
/// thresholds — invalid entries are skipped, nothing here throws. A null
/// column (the schema's "use the defaults", which are not defined yet)
/// means no alerts. Thresholds that round to 0 bps are dropped: with the
/// baseline at 0 they could never fire.
List<int> parseAlertThresholdsToBps(String? json) {
  if (json == null) return const <int>[];
  try {
    final decoded = jsonDecode(json);
    if (decoded is! List) return const <int>[];
    final points = <int>[];
    for (final entry in decoded) {
      final bps = _decimalStringToBps(entry.toString());
      if (bps != null && bps > 0) points.add(bps);
    }
    final sorted = points.toSet().toList()..sort();
    return sorted;
  } on FormatException {
    return const <int>[];
  }
}

/// Converts one decimal string in (0, 1] to basis points, or null when
/// the string is not a valid threshold.
int? _decimalStringToBps(String value) {
  final match = _thresholdPattern.firstMatch(value);
  if (match == null) return null;
  final wholeDigits = match.group(1)!;
  final fractionDigits = match.group(2) ?? '';
  // The (0, 1] rule as pure string surgery: a zero whole part needs a
  // non-zero fraction; a whole part of 1 needs an all-zero fraction.
  final whole = wholeDigits.replaceFirst(RegExp('^0+'), '');
  final fraction = fractionDigits.replaceAll(RegExp(r'0+$'), '');
  final inRange = whole.isEmpty
      ? fraction.isNotEmpty
      : whole == '1' && fraction.isEmpty;
  if (!inRange) return null;
  // Exact decimal -> basis points: scale the unscaled integer by 10^4,
  // rounding half-up when the fraction has more than four places.
  final scale = fractionDigits.length;
  final unscaled = BigInt.parse('$wholeDigits$fractionDigits');
  final BigInt bps;
  if (scale <= 4) {
    bps = unscaled * BigInt.from(10).pow(4 - scale);
  } else {
    final divisor = BigInt.from(10).pow(scale - 4);
    bps = (unscaled * BigInt.two + divisor) ~/ (divisor * BigInt.two);
  }
  return bps.toInt();
}

/// Returns the thresholds newly crossed moving from [previousBps] to
/// [currentBps], in ascending order.
///
/// A threshold counts as crossed when
/// `previousBps < threshold <= currentBps`: landing exactly on the
/// threshold counts, while moving downward (refunds, deleted
/// transactions) never fires — the interval is empty when
/// `currentBps <= previousBps`.
List<int> newlyCrossedThresholds({
  required List<int> thresholdsBps,
  required int previousBps,
  required int currentBps,
}) {
  final crossed = <int>[
    for (final threshold in thresholdsBps)
      if (previousBps < threshold && threshold <= currentBps) threshold,
  ]..sort();
  return crossed;
}

/// Per-budget alert memory: which thresholds already fired in the current
/// period, and the last observed percent-used.
///
/// UI-free: the Riverpod notifier in `data/threshold_alerts.dart` feeds
/// it one evaluation per watched budget and turns the returned events
/// into banner state.
class ThresholdTracker {
  final Map<String, _ThresholdMemory> _memory = {};

  /// Evaluates one budget's current percent-used against its thresholds.
  ///
  /// Returns one [ThresholdEvent] per newly crossed threshold (see
  /// [newlyCrossedThresholds]); already-fired thresholds in the same
  /// period never re-fire. When [periodStart] differs from the last
  /// evaluation for [budgetId] — the period rolled over — the fired set
  /// and the previous-percent baseline reset, so the new period alerts
  /// from 0% again. The first observation of a budget-period also
  /// baselines at 0%, so a budget already past a threshold alerts once,
  /// then dedupes.
  List<ThresholdEvent> evaluate({
    required String budgetId,
    required String? budgetName,
    required String? alertThresholdsJson,
    required int percentUsedBps,
    required DateTime periodStart,
  }) {
    var memory = _memory[budgetId];
    if (memory == null || memory.periodStart != periodStart) {
      memory = _ThresholdMemory(periodStart);
      _memory[budgetId] = memory;
    }
    final events = <ThresholdEvent>[];
    for (final thresholdBps in newlyCrossedThresholds(
      thresholdsBps: parseAlertThresholdsToBps(alertThresholdsJson),
      previousBps: memory.previousBps,
      currentBps: percentUsedBps,
    )) {
      if (memory.fired.add(thresholdBps)) {
        events.add(
          ThresholdEvent(
            budgetId: budgetId,
            budgetName: budgetName,
            thresholdBps: thresholdBps,
            percentUsedBps: percentUsedBps,
            periodStart: periodStart,
          ),
        );
      }
    }
    memory.previousBps = percentUsedBps;
    return events;
  }

  /// Drops memory for budgets no longer watched (archived or deleted).
  void pruneExcept(Set<String> budgetIds) {
    _memory.removeWhere((budgetId, _) => !budgetIds.contains(budgetId));
  }
}

/// Mutable per-budget alert state held by [ThresholdTracker].
class _ThresholdMemory {
  /// Creates memory for a period starting at [periodStart].
  new(this.periodStart);

  /// First day of the period this memory belongs to.
  final DateTime periodStart;

  /// Thresholds (bps) already fired in this period.
  final Set<int> fired = <int>{};

  /// Last observed percent-used in basis points; the next evaluation
  /// measures upward crossings from here.
  int previousBps = 0;
}
