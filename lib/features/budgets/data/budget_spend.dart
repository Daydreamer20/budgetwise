import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/budgets.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/budgets/domain/budget_periods.dart';
import 'package:budgetwise/features/budgets/domain/budget_progress.dart';
import 'package:meta/meta.dart';

/// How many past periods the budget detail screen shows.
///
/// The spend query covers one extra period before the displayed window:
/// that unseen period seeds the rollover carry chain (its carry-in is
/// assumed zero), so every displayed period's carry-in is chained from
/// real spend rather than assumed. See DECISIONS.md.
const int budgetHistoryDepth = 6;

/// What the progress computation needs from a budget row.
///
/// Pure value object: derived from a [Budget] row plus the effective
/// month-start day, with no database access. The data layer
/// (`budgets_providers.dart`) watches the row, builds the spec, and feeds
/// expense transactions through [aggregateBudgetSpend].
@immutable
class BudgetSpendSpec {
  /// Creates the spec.
  const new({
    required this.budgetId,
    required this.scope,
    required this.amountMinor,
    required this.currencyCode,
    required this.rolloverEnabled,
    required this.periods,
  }) : assert(
         periods.length == budgetHistoryDepth + 1,
         'periods must hold the carry-seed period plus budgetHistoryDepth '
         'displayed periods',
       );

  /// Derives the spec from a [budget] row.
  ///
  /// [monthStartDay] is the global setting; the budget's own
  /// [Budget.monthStartDay] wins when set. The canonical period is
  /// [budgetPeriod] of the anchor; [periods] walks back
  /// [budgetHistoryDepth] further periods (oldest first) for the carry
  /// seed and the displayed history.
  factory forBudget(Budget budget, {required int monthStartDay}) {
    var input = BudgetPeriodInput(
      periodType: budget.periodType,
      anchorStartDate: budget.anchorStartDate,
      customEndDate: budget.customEndDate,
      monthStartDay: budget.monthStartDay ?? monthStartDay,
    );
    final reversed = <DatePeriod>[budgetPeriod(input)];
    for (var i = 0; i < budgetHistoryDepth; i++) {
      final previous = previousBudgetPeriod(input);
      reversed.add(previous);
      input = BudgetPeriodInput(
        periodType: input.periodType,
        anchorStartDate: previous.start,
        customEndDate: input.periodType == BudgetPeriodType.custom
            ? previous.end
            : null,
        monthStartDay: input.monthStartDay,
      );
    }
    return BudgetSpendSpec(
      budgetId: budget.id,
      scope: budget.scope,
      amountMinor: budget.amountMinor,
      currencyCode: budget.currencyCode,
      rolloverEnabled: budget.rolloverEnabled,
      periods: reversed.reversed.toList(),
    );
  }

  /// The budget this spec was derived from.
  final String budgetId;

  /// What the budget covers.
  final BudgetScope scope;

  /// Nominal budget amount in minor units.
  final int amountMinor;

  /// ISO 4217 currency of the budget; transactions in other currencies
  /// are excluded from spend (no FX source — see DECISIONS.md).
  final String currencyCode;

  /// Whether leftover/overspend chains into the next period.
  final bool rolloverEnabled;

  /// Periods oldest → newest: one unseen carry-seed period followed by
  /// the [budgetHistoryDepth] displayed periods. The last entry is the
  /// budget's canonical (current) period.
  final List<DatePeriod> periods;

  /// The budget's canonical period (the last entry of [periods]).
  DatePeriod get period => periods.last;

  /// Inclusive start of the transaction window the data layer watches.
  DateTime get queryStart => periods.first.start;

  /// Exclusive end of the transaction window the data layer watches.
  DateTime get queryEndExclusive => dayAfter(periods.last.end);
}

/// Budget-level spend of one past period, for the history list.
@immutable
class BudgetPeriodHistory {
  /// Creates the entry.
  const new({
    required this.period,
    required this.spentMinor,
    required this.effectiveMinor,
    required this.carryInMinor,
  });

  /// The period this entry covers.
  final DatePeriod period;

  /// Expense spend in the period, in budget-currency minor units.
  final int spentMinor;

  /// What the period could spend: nominal amount + [carryInMinor].
  final int effectiveMinor;

  /// Rollover chained in from the previous period (0 without rollover).
  final int carryInMinor;

  /// [effectiveMinor] − [spentMinor]; negative when the period overspent.
  /// Chains as the next period's [carryInMinor] when rollover is on.
  int get remainingMinor => effectiveMinor - spentMinor;

  /// Whether the period spent more than its effective budget.
  bool get overBudget => spentMinor > effectiveMinor;
}

/// The aggregated result feeding the budgets UI: progress for the
/// canonical period plus the per-period history.
@immutable
class BudgetSpendAggregate {
  /// Creates the aggregate.
  const new({required this.progress, required this.history});

  /// Progress for the budget's canonical period (drives the list rows
  /// and the detail header).
  final BudgetProgress progress;

  /// Per-period entries, oldest → newest, [budgetHistoryDepth] long.
  final List<BudgetPeriodHistory> history;
}

/// Folds expense [transactions] into a [BudgetSpendAggregate] for [spec].
///
/// Pure: no I/O, no `DateTime.now()` — [today] is injected date-only.
/// [transactions] must already be expense-only rows inside the half-open
/// window from `spec.queryStart` (inclusive) to `spec.queryEndExclusive`
/// (exclusive); this function additionally
/// drops rows whose currency differs from the spec's currency and, for
/// scoped budgets, rows whose category is not in [allocatedByCategoryMinor].
///
/// Spend rules (also logged in DECISIONS.md):
/// - Transfers and income are never spend: the data layer filters
///   transaction types before calling (per the Task 2 contract).
/// - Cross-currency rows are excluded: minor units of another currency
///   cannot be added to the budget's currency without an FX source.
/// - Scoped budgets match exact category ids — a transaction counts only
///   when its category is one of the allocated ones (no parent/child
///   rollup in v1).
/// - Rollover chains oldest → newest: each period's carry-in is the
///   previous period's `effective − spent` (possibly negative); the
///   unseen oldest period seeds the chain with carry-in 0. Without
///   rollover every carry-in is 0.
BudgetSpendAggregate aggregateBudgetSpend({
  required BudgetSpendSpec spec,
  required List<Transaction> transactions,
  required Map<String, int> allocatedByCategoryMinor,
  required DateTime today,
}) {
  final scoped = spec.scope != BudgetScope.overall;
  if (scoped) {
    for (final amount in allocatedByCategoryMinor.values) {
      if (amount < 0) {
        throw ArgumentError.value(
          amount,
          'allocatedByCategoryMinor',
          'must be >= 0',
        );
      }
    }
  }

  // Per-period spend, oldest → newest.
  final spentPerPeriod = List<int>.filled(spec.periods.length, 0);
  // Per-category spend inside the canonical period, for scoped budgets.
  final spentByCategory = <String, int>{};
  final canonical = spec.period;
  for (final transaction in transactions) {
    if (transaction.currencyCode != spec.currencyCode) continue;
    final categoryId = transaction.categoryId;
    if (scoped &&
        (categoryId == null ||
            !allocatedByCategoryMinor.containsKey(categoryId))) {
      continue;
    }
    final day = dateOnly(transaction.occurredAt);
    for (var i = 0; i < spec.periods.length; i++) {
      if (spec.periods[i].contains(day)) {
        spentPerPeriod[i] += transaction.amountMinor;
        break;
      }
    }
    if (scoped && categoryId != null && canonical.contains(day)) {
      spentByCategory.update(
        categoryId,
        (sum) => sum + transaction.amountMinor,
        ifAbsent: () => transaction.amountMinor,
      );
    }
  }

  // Rollover carry chain, oldest → newest.
  var carryIn = 0;
  final chained = <BudgetPeriodHistory>[];
  for (var i = 0; i < spec.periods.length; i++) {
    final effective = spec.amountMinor + carryIn;
    chained.add(
      BudgetPeriodHistory(
        period: spec.periods[i],
        spentMinor: spentPerPeriod[i],
        effectiveMinor: effective,
        carryInMinor: carryIn,
      ),
    );
    carryIn = spec.rolloverEnabled ? effective - spentPerPeriod[i] : 0;
  }
  // The oldest entry only seeds the chain; the UI shows the rest.
  final history = chained.sublist(1);
  final current = chained.last;

  final progress = BudgetProgressCalculator.calculate(
    BudgetProgressInput(
      amountMinor: spec.amountMinor,
      period: canonical,
      today: dateOnly(today),
      carryInMinor: current.carryInMinor,
      scope: spec.scope,
      totalSpentMinor: scoped ? null : current.spentMinor,
      spentByCategoryMinor: scoped
          ? {
              for (final id in allocatedByCategoryMinor.keys)
                id: spentByCategory[id] ?? 0,
            }
          : const <String, int>{},
      allocatedByCategoryMinor: allocatedByCategoryMinor,
    ),
  );
  return BudgetSpendAggregate(progress: progress, history: history);
}
