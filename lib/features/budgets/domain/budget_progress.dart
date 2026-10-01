import 'package:budgetwise/core/database/tables/budgets.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:meta/meta.dart';

/// How actual spend compares to the linear expectation at "today".
enum BudgetPacing {
  /// Spend equals the linear expectation for the elapsed days
  /// (or nothing is spent yet and no days have elapsed).
  onTrack,

  /// Spending slower than the linear pace — under budget so far.
  ahead,

  /// Spending faster than the linear pace, but still within budget.
  behind,

  /// Spent more than the effective budget.
  over,
}

/// Plain value input for [BudgetProgressCalculator.calculate].
///
/// Everything is a simple value — ints, dates, enums, maps — so the
/// calculator stays trivially unit-testable with no DAOs or drift rows.
///
/// Transaction-type filtering is the caller's job: pass only expense spend
/// here. Transfers are never spend and income is never spend (DECISIONS.md);
/// the data layer (Task 3) filters transaction types before aggregating.
@immutable
class BudgetProgressInput {
  /// Creates the input.
  const new({
    required this.amountMinor,
    required this.period,
    required this.today,
    this.carryInMinor = 0,
    this.scope = BudgetScope.overall,
    this.totalSpentMinor,
    this.dailySpendMinor,
    this.spentByCategoryMinor = const <String, int>{},
    this.allocatedByCategoryMinor = const <String, int>{},
  });

  /// Nominal budget amount in minor units; must be >= 0.
  final int amountMinor;

  /// Period the budget covers (inclusive start/end, date-only).
  final DatePeriod period;

  /// "Today", injected — the calculator never reads [DateTime.now].
  /// Time-of-day is stripped.
  final DateTime today;

  /// Rollover from the previous period in minor units. May be negative
  /// when the previous period overspent; it shrinks the effective budget.
  final int carryInMinor;

  /// Budget scope. [BudgetScope.category]/[BudgetScope.group] require
  /// [spentByCategoryMinor] as the spend source; [BudgetScope.overall]
  /// forbids both per-category maps.
  final BudgetScope scope;

  /// Total spent in the period in minor units (>= 0).
  ///
  /// Exactly one spend source is required: [totalSpentMinor],
  /// [dailySpendMinor], or a non-empty [spentByCategoryMinor].
  final int? totalSpentMinor;

  /// Spend per calendar day in minor units, index 0 = the period's start day.
  /// Length must equal [DatePeriod.dayCount]; entries must be >= 0.
  final List<int>? dailySpendMinor;

  /// Category id → spent in minor units (>= 0). The required spend source
  /// for [BudgetScope.category]/[BudgetScope.group] budgets; the
  /// calculator aggregates it by summation.
  final Map<String, int> spentByCategoryMinor;

  /// Category id → allocated amount in minor units (>= 0), for
  /// per-category progress lines on scoped budgets. Must be empty for
  /// [BudgetScope.overall].
  final Map<String, int> allocatedByCategoryMinor;
}

/// Per-category progress line for [BudgetScope.category]/[BudgetScope.group]
/// budgets.
///
/// Rollover ([BudgetProgressInput.carryInMinor]) applies at the budget
/// level only — it is not distributed across categories — so each line
/// compares the category's own spend against its own allocation.
@immutable
class CategoryBudgetProgress {
  /// Creates the line.
  const new({
    required this.categoryId,
    required this.allocatedMinor,
    required this.spentMinor,
    required this.remainingMinor,
    required this.percentUsedBasisPoints,
    required this.overBudget,
  });

  /// Category this line covers.
  final String categoryId;

  /// Allocated amount in minor units.
  final int allocatedMinor;

  /// Spent in minor units.
  final int spentMinor;

  /// [allocatedMinor] − [spentMinor]; negative when over the allocation.
  final int remainingMinor;

  /// Spend as a share of the allocation in basis points (10000 = 100%),
  /// rounded half-up; not clamped (overspend reads e.g. 15000).
  final int percentUsedBasisPoints;

  /// Whether the category spent more than its allocation.
  final bool overBudget;

  @override
  String toString() =>
      'CategoryBudgetProgress($categoryId: spent=$spentMinor of '
      '$allocatedMinor, $percentUsedBasisPoints bps)';
}

/// Budget progress for one period. All money is integer minor units;
/// all percentages are integer basis points — never `double`.
@immutable
class BudgetProgress {
  /// Creates the value.
  const new({
    required this.amountMinor,
    required this.carryInMinor,
    required this.effectiveBudgetMinor,
    required this.spentMinor,
    required this.remainingMinor,
    required this.percentUsedBasisPoints,
    required this.daysElapsed,
    required this.daysTotal,
    required this.daysRemaining,
    required this.expectedSpendByNowMinor,
    required this.projectedTotalMinor,
    required this.overBudget,
    required this.pacing,
    required this.periodStart,
    required this.periodEnd,
    required this.scope,
    required this.categoryProgress,
  });

  /// Nominal budget amount in minor units.
  final int amountMinor;

  /// Rollover from the previous period in minor units (may be negative).
  final int carryInMinor;

  /// [amountMinor] + [carryInMinor]: what the period may actually spend.
  final int effectiveBudgetMinor;

  /// Total spent in the period in minor units.
  final int spentMinor;

  /// [effectiveBudgetMinor] − [spentMinor]; negative when over budget.
  final int remainingMinor;

  /// [spentMinor] as a share of [effectiveBudgetMinor] in basis points
  /// (10000 = 100%), rounded half-up; not clamped at 100%
  /// (overspend reads e.g. 15000 for 150%).
  final int percentUsedBasisPoints;

  /// Days from the period start through "today" (inclusive), clamped to
  /// [0, daysTotal].
  final int daysElapsed;

  /// Calendar days in the period.
  final int daysTotal;

  /// [daysTotal] − [daysElapsed]: days left in the period after "today".
  final int daysRemaining;

  /// Linear pacing expectation in minor units:
  /// `effectiveBudget × daysElapsed ÷ daysTotal`, rounded half-up.
  final int expectedSpendByNowMinor;

  /// Run-rate projection in minor units:
  /// `spent × daysTotal ÷ daysElapsed`, rounded half-up;
  /// 0 when no days have elapsed (nothing observed yet).
  final int projectedTotalMinor;

  /// Whether [spentMinor] exceeds [effectiveBudgetMinor].
  final bool overBudget;

  /// Pacing status; color mapping to UI states happens in Task 3.
  final BudgetPacing pacing;

  /// First day of the period.
  final DateTime periodStart;

  /// Last day of the period.
  final DateTime periodEnd;

  /// Budget scope this progress was computed for.
  final BudgetScope scope;

  /// Per-category lines for scoped budgets (sorted by category id);
  /// empty for [BudgetScope.overall].
  final List<CategoryBudgetProgress> categoryProgress;

  /// Carry-out for the next period: [remainingMinor], i.e. effective
  /// budget minus spend. May be negative when the period overspent —
  /// pass it as the next period's [BudgetProgressInput.carryInMinor].
  int get carryOutMinor => remainingMinor;

  @override
  String toString() =>
      'BudgetProgress(spent=$spentMinor of $effectiveBudgetMinor, '
      '$percentUsedBasisPoints bps, pacing=$pacing)';
}

/// Pure domain math for budget progress: rollover, pacing, projection.
///
/// No I/O, no `DateTime.now()`, no doubles. All money stays in integer
/// minor units; percentages are integer basis points; intermediate
/// products use [BigInt] so large amounts cannot overflow.
///
/// Rounding rules (also logged in DECISIONS.md):
/// - Basis points (per-10k; 10000 = 100%) — finer than per-mille for UI
///   progress bars.
/// - Round half-up via `(2·n + d) ÷ (2·d)` on exact integers. Half-up is
///   defined for non-negative operands; negative values (possible with a
///   negative carry-in) truncate toward zero, matching Dart `~/`.
/// - [BudgetProgress.expectedSpendByNowMinor]:
///   `effective × elapsed ÷ total`, half-up.
/// - [BudgetProgress.projectedTotalMinor]:
///   `spent × total ÷ elapsed`, half-up; 0 when `elapsed == 0`
///   (no observed days → no projection).
/// - [BudgetProgress.percentUsedBasisPoints] with `effective <= 0`:
///   any spend against a zero/negative budget reads as fully used
///   (10000 bps); zero spend reads as 0. Otherwise the ratio is not
///   clamped — 150% overspend reads 15000.
abstract final class BudgetProgressCalculator {
  /// Computes [BudgetProgress] from [input].
  ///
  /// Throws [ArgumentError] when [BudgetProgressInput.amountMinor] is
  /// negative, when the spend source is missing or ambiguous (exactly one
  /// of total / per-day / per-category is required), when a per-day list
  /// has the wrong length or any amount is negative, or when the
  /// per-category maps disagree with [BudgetProgressInput.scope].
  static BudgetProgress calculate(BudgetProgressInput input) {
    if (input.amountMinor < 0) {
      throw ArgumentError.value(
        input.amountMinor,
        'amountMinor',
        'must be >= 0',
      );
    }
    final period = input.period;
    final today = dateOnly(input.today);
    final daysTotal = period.dayCount;

    final spent = _spentMinor(input, daysTotal);
    final effective = input.amountMinor + input.carryInMinor;
    final remaining = effective - spent;

    final daysElapsed = _daysElapsed(period, today);
    final daysRemaining = daysTotal - daysElapsed;

    final percent = _percentBasisPoints(part: spent, whole: effective);
    final expected = _halfUpDivide(
      BigInt.from(effective) * BigInt.from(daysElapsed),
      BigInt.from(daysTotal),
    );
    final projected = daysElapsed == 0
        ? 0
        : _halfUpDivide(
            BigInt.from(spent) * BigInt.from(daysTotal),
            BigInt.from(daysElapsed),
          );

    final overBudget = spent > effective;
    final BudgetPacing pacing;
    if (overBudget) {
      pacing = BudgetPacing.over;
    } else if (spent > expected) {
      pacing = BudgetPacing.behind;
    } else if (spent < expected) {
      pacing = BudgetPacing.ahead;
    } else {
      pacing = BudgetPacing.onTrack;
    }

    return BudgetProgress(
      amountMinor: input.amountMinor,
      carryInMinor: input.carryInMinor,
      effectiveBudgetMinor: effective,
      spentMinor: spent,
      remainingMinor: remaining,
      percentUsedBasisPoints: percent,
      daysElapsed: daysElapsed,
      daysTotal: daysTotal,
      daysRemaining: daysRemaining,
      expectedSpendByNowMinor: expected,
      projectedTotalMinor: projected,
      overBudget: overBudget,
      pacing: pacing,
      periodStart: period.start,
      periodEnd: period.end,
      scope: input.scope,
      categoryProgress: _categoryProgress(input),
    );
  }

  /// Carry-out for the next period: effective budget minus spend.
  ///
  /// May be negative when the period overspent; pass the result as the
  /// next period's [BudgetProgressInput.carryInMinor]. Equivalent to
  /// [BudgetProgress.carryOutMinor].
  static int carryOutMinor({
    required int effectiveBudgetMinor,
    required int spentMinor,
  }) => effectiveBudgetMinor - spentMinor;

  /// Total spend from the single required spend source, validated.
  static int _spentMinor(BudgetProgressInput input, int daysTotal) {
    final fromDaily = input.dailySpendMinor;
    final fromTotal = input.totalSpentMinor;
    final fromCategories = input.spentByCategoryMinor;
    final sources = [
      if (fromDaily != null) 'dailySpendMinor',
      if (fromTotal != null) 'totalSpentMinor',
      if (fromCategories.isNotEmpty) 'spentByCategoryMinor',
    ];
    if (sources.length != 1) {
      throw ArgumentError(
        'Exactly one spend source is required; got: ${sources.join(', ')}',
      );
    }
    final scoped = input.scope != BudgetScope.overall;
    if (scoped && fromCategories.isEmpty) {
      throw ArgumentError(
        'Scoped budgets (category/group) must pass spentByCategoryMinor',
      );
    }
    if (!scoped &&
        (fromCategories.isNotEmpty ||
            input.allocatedByCategoryMinor.isNotEmpty)) {
      throw ArgumentError('Overall budgets must not pass per-category maps');
    }
    if (fromDaily != null) {
      if (fromDaily.length != daysTotal) {
        throw ArgumentError.value(
          fromDaily.length,
          'dailySpendMinor.length',
          'must equal the period day count ($daysTotal)',
        );
      }
      var sum = 0;
      for (var i = 0; i < fromDaily.length; i++) {
        final day = fromDaily[i];
        if (day < 0) {
          throw ArgumentError.value(day, 'dailySpendMinor[$i]', 'must be >= 0');
        }
        sum += day;
      }
      return sum;
    }
    if (fromTotal != null) {
      if (fromTotal < 0) {
        throw ArgumentError.value(fromTotal, 'totalSpentMinor', 'must be >= 0');
      }
      return fromTotal;
    }
    var sum = 0;
    for (final entry in fromCategories.entries) {
      if (entry.value < 0) {
        throw ArgumentError.value(
          entry.value,
          'spentByCategoryMinor[${entry.key}]',
          'must be >= 0',
        );
      }
      sum += entry.value;
    }
    return sum;
  }

  /// Per-category progress lines for scoped budgets, sorted by category
  /// id; empty for overall budgets.
  static List<CategoryBudgetProgress> _categoryProgress(
    BudgetProgressInput input,
  ) {
    if (input.scope == BudgetScope.overall) return const [];
    for (final entry in input.allocatedByCategoryMinor.entries) {
      if (entry.value < 0) {
        throw ArgumentError.value(
          entry.value,
          'allocatedByCategoryMinor[${entry.key}]',
          'must be >= 0',
        );
      }
    }
    final ids = <String>{
      ...input.allocatedByCategoryMinor.keys,
      ...input.spentByCategoryMinor.keys,
    }.toList()..sort();
    return [
      for (final id in ids)
        CategoryBudgetProgress(
          categoryId: id,
          allocatedMinor: input.allocatedByCategoryMinor[id] ?? 0,
          spentMinor: input.spentByCategoryMinor[id] ?? 0,
          remainingMinor:
              (input.allocatedByCategoryMinor[id] ?? 0) -
              (input.spentByCategoryMinor[id] ?? 0),
          percentUsedBasisPoints: _percentBasisPoints(
            part: input.spentByCategoryMinor[id] ?? 0,
            whole: input.allocatedByCategoryMinor[id] ?? 0,
          ),
          overBudget:
              (input.spentByCategoryMinor[id] ?? 0) >
              (input.allocatedByCategoryMinor[id] ?? 0),
        ),
    ];
  }

  /// Days from the period start through `today` (inclusive), clamped to
  /// `[0, period.dayCount]`. Calendar math only — no [Duration].
  static int _daysElapsed(DatePeriod period, DateTime today) {
    if (today.isBefore(period.start)) return 0;
    final end = today.isAfter(period.end) ? period.end : today;
    return DatePeriod(start: period.start, end: end).dayCount;
  }

  /// `part ÷ whole` in basis points (10000 = 100%), rounded half-up.
  ///
  /// Not clamped: overspend reads above 10000. When `whole <= 0` the
  /// ratio is undefined — any positive spend reads as fully used
  /// (10000), zero spend as 0.
  static int _percentBasisPoints({required int part, required int whole}) {
    if (whole > 0) {
      return _halfUpDivide(
        BigInt.from(part) * BigInt.from(10000),
        BigInt.from(whole),
      );
    }
    return part > 0 ? 10000 : 0;
  }

  /// `numerator ÷ denominator`, rounded half-up, as an int.
  ///
  /// [denominator] must be positive. Exact [BigInt] arithmetic — no
  /// doubles, no overflow. Half-up applies to non-negative numerators;
  /// negative numerators truncate toward zero (Dart `~/`).
  static int _halfUpDivide(BigInt numerator, BigInt denominator) {
    final doubled = numerator * BigInt.two;
    final divisor = denominator * BigInt.two;
    if (doubled >= BigInt.zero) {
      return ((doubled + denominator) ~/ divisor).toInt();
    }
    return (doubled ~/ divisor).toInt();
  }
}

/// UI health state derived from [BudgetProgress]: the color state of the
/// budgets list progress bars (Task 3).
enum BudgetHealth {
  /// Within budget and on pace — theme primary green.
  onTrack,

  /// Within budget but needs attention — amber/orange.
  warning,

  /// Over the effective budget — red.
  over,
}

/// Maps [BudgetProgress] to a [BudgetHealth] color state.
///
/// - [BudgetHealth.over] when [BudgetProgress.overBudget] is true.
/// - [BudgetHealth.warning] when at least 80% of the effective budget is
///   used ([BudgetProgress.percentUsedBasisPoints] ≥ 8000 basis points)
///   or pacing is [BudgetPacing.behind] (spending faster than the linear
///   expectation while still within budget).
/// - [BudgetHealth.onTrack] otherwise.
///
/// The 80%-used rule is a fixed product decision (see DECISIONS.md); the
/// per-budget alert thresholds stored on the budget row feed the
/// notification service (Phase 2, Task 5), not this indicator.
BudgetHealth budgetHealth(BudgetProgress progress) {
  if (progress.overBudget) return BudgetHealth.over;
  if (progress.percentUsedBasisPoints >= 8000) return BudgetHealth.warning;
  if (progress.pacing == BudgetPacing.behind) return BudgetHealth.warning;
  return BudgetHealth.onTrack;
}
