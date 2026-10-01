import 'package:budgetwise/core/utils/periods.dart';
import 'package:meta/meta.dart';

/// Average month length in days (365.25 / 12 = 30.4375), scaled by 10000
/// so the projection stays in integer arithmetic.
const int _monthDaysScaled = 304375;

/// The scale factor shared by the month-length constant above.
const int _scale = 10000;

/// Input to [projectGoal].
@immutable
class GoalProjectionInput {
  /// Creates the projection input. All dates are treated as date-only
  /// (time-of-day is stripped).
  const new({
    required this.savedMinor,
    required this.targetMinor,
    required this.startDate,
    required this.today,
    this.targetDate,
  });

  /// Net saved so far, in minor units of the goal's currency (signed —
  /// withdrawals reduce it).
  final int savedMinor;

  /// Target amount in minor units; must be positive.
  final int targetMinor;

  /// When saving started (the goal's `createdAt`); the pace baseline.
  final DateTime startDate;

  /// The day the projection is computed for.
  final DateTime today;

  /// Optional deadline (the goal's `targetDate`); null = open-ended.
  final DateTime? targetDate;
}

/// The on-track projection of a savings goal.
///
/// Everything is derived from [GoalProjectionInput] with integer math
/// only (see DECISIONS.md for the formula). Nulls mark "unknown", never
/// zero: a null [requiredMonthlyMinor] means there is no deadline to be
/// required against, and a null [actualPaceMonthlyMinor] means no day has
/// elapsed yet to measure a pace from.
@immutable
class GoalProjection {
  /// Creates a projection.
  const new({
    required this.requiredMonthlyMinor,
    required this.actualPaceMonthlyMinor,
    required this.onTrack,
    required this.projectedCompletionDate,
    required this.daysRemaining,
  });

  /// Monthly saving needed to hit the target exactly on the target date.
  ///
  /// Null when there is no target date, the goal is already funded, or
  /// the target date has passed.
  final int? requiredMonthlyMinor;

  /// Observed monthly saving pace since [GoalProjectionInput.startDate],
  /// rounded half-up.
  ///
  /// Null when no full day has elapsed yet.
  final int? actualPaceMonthlyMinor;

  /// Whether the observed pace meets the required pace.
  ///
  /// Null without a target date, without a measurable pace, or when the
  /// required pace is undefined. True once funded; false once past the
  /// target date while unfunded.
  final bool? onTrack;

  /// The date the goal completes at the current pace.
  ///
  /// Null when the pace is unknown or not positive. [DateTime] date-only.
  /// Equals today when already funded.
  final DateTime? projectedCompletionDate;

  /// Whole days from today to the target date (negative when past due);
  /// null without a target date.
  final int? daysRemaining;
}

/// Computes the on-track projection of a savings goal.
///
/// Formula (integer-only, see DECISIONS.md):
/// * `elapsedDays` = whole days from `startDate` to `today`
/// * `daysRemaining` = whole days from `today` to `targetDate`
/// * required monthly = ceil(remaining × 30.4375 / daysRemaining)
/// * actual pace = round-half-up(saved × 30.4375 / elapsedDays)
/// * on track ⟺ pace ≥ required (funded ⟹ true; past due ⟹ false)
/// * projected completion = today + ceil(remaining × 30.4375 / pace) days
GoalProjection projectGoal(GoalProjectionInput input) {
  final today = dateOnly(input.today);
  final start = dateOnly(input.startDate);
  final elapsedDays = _wholeDaysBetween(start, today).clamp(0, 1 << 30);
  final remaining = input.targetMinor - input.savedMinor;
  final funded = remaining <= 0;
  final targetDate = input.targetDate == null
      ? null
      : dateOnly(input.targetDate!);
  final daysRemaining = targetDate == null
      ? null
      : _wholeDaysBetween(today, targetDate);

  int? required;
  if (targetDate != null && !funded && daysRemaining! > 0) {
    required = _ceilDiv(
      BigInt.from(remaining) * BigInt.from(_monthDaysScaled),
      BigInt.from(daysRemaining) * BigInt.from(_scale),
    );
  }

  int? pace;
  if (elapsedDays > 0) {
    pace = _roundHalfUp(
      BigInt.from(input.savedMinor) * BigInt.from(_monthDaysScaled),
      BigInt.from(elapsedDays) * BigInt.from(_scale),
    );
  }

  bool? onTrack;
  if (targetDate != null) {
    if (funded) {
      onTrack = true;
    } else if (daysRemaining! <= 0) {
      onTrack = false;
    } else if (pace != null && required != null) {
      onTrack = pace >= required;
    }
  }

  DateTime? projected;
  if (funded) {
    projected = today;
  } else if (pace != null && pace > 0) {
    final days = _ceilDiv(
      BigInt.from(remaining) * BigInt.from(_monthDaysScaled),
      BigInt.from(pace) * BigInt.from(_scale),
    );
    projected = addDays(today, days);
  }

  return GoalProjection(
    requiredMonthlyMinor: required,
    actualPaceMonthlyMinor: pace,
    onTrack: onTrack,
    projectedCompletionDate: projected,
    daysRemaining: daysRemaining,
  );
}

/// Whole calendar days from [a] to [b] (both date-only), via UTC midnights
/// so DST transitions cannot skew the count.
int _wholeDaysBetween(DateTime a, DateTime b) {
  final ua = DateTime.utc(a.year, a.month, a.day);
  final ub = DateTime.utc(b.year, b.month, b.day);
  return ub.difference(ua).inDays;
}

/// ceil(a / b) for positive a and b.
int _ceilDiv(BigInt a, BigInt b) => ((a + b - BigInt.one) ~/ b).toInt();

/// round-half-up(a / b); b must be positive. Rounds half away from zero
/// for negative a (pace is descriptive, not a bound).
int _roundHalfUp(BigInt a, BigInt b) {
  if (a >= BigInt.zero) {
    return ((a * BigInt.two + b) ~/ (b * BigInt.two)).toInt();
  }
  return -_roundHalfUp(-a, b);
}
