import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/recurring_rules.dart';
import 'package:meta/meta.dart';

/// Converts a recurring amount to its monthly equivalent, in minor units.
///
/// All money math is exact integer arithmetic — never double. Division
/// rounds half-up (the same convention as `BudgetProgressCalculator`).
/// A year is treated as 12 months, 52 weeks, 365 days, so weekly and daily
/// rules use documented approximations (see DECISIONS.md); monthly and
/// yearly rules are exact.
///
/// [interval] must be >= 1 — the recurring service enforces this on write,
/// so every persisted rule satisfies it.
int monthlyEquivalentMinor({
  required int amountMinor,
  required RecurrenceFrequency frequency,
  required int interval,
}) {
  if (interval < 1) {
    throw ArgumentError.value(interval, 'interval', 'Must be >= 1');
  }
  return switch (frequency) {
    // 365 days per year / 12 months, one occurrence per [interval] days.
    RecurrenceFrequency.daily => _mulDivHalfUp(amountMinor, 365, 12 * interval),
    // 52 weeks per year / 12 months, one occurrence per [interval] weeks.
    RecurrenceFrequency.weekly => _mulDivHalfUp(amountMinor, 52, 12 * interval),
    RecurrenceFrequency.monthly => _mulDivHalfUp(amountMinor, 1, interval),
    RecurrenceFrequency.yearly => _mulDivHalfUp(amountMinor, 1, 12 * interval),
  };
}

/// Converts a recurring amount to its yearly equivalent, in minor units.
///
/// Same conventions as [monthlyEquivalentMinor]. Computed directly from
/// the rule's own amount — not via the monthly figure — so a yearly
/// rule's amount is never distorted by an intermediate rounding step
/// (e.g. $100/year stays $100/year, not 12 × $8.33).
int yearlyEquivalentMinor({
  required int amountMinor,
  required RecurrenceFrequency frequency,
  required int interval,
}) {
  if (interval < 1) {
    throw ArgumentError.value(interval, 'interval', 'Must be >= 1');
  }
  return switch (frequency) {
    RecurrenceFrequency.daily => _mulDivHalfUp(amountMinor, 365, interval),
    RecurrenceFrequency.weekly => _mulDivHalfUp(amountMinor, 52, interval),
    RecurrenceFrequency.monthly => _mulDivHalfUp(amountMinor, 12, interval),
    RecurrenceFrequency.yearly => _mulDivHalfUp(amountMinor, 1, interval),
  };
}

/// `value * numerator / denominator`, rounded half-up, exact.
///
/// All operands here are non-negative (amounts are positive, the factors
/// are positive), so half-up is `(2·v·n + d) ÷ (2·d)`. `BigInt`
/// intermediates — no overflow, no doubles.
int _mulDivHalfUp(int value, int numerator, int denominator) {
  final result =
      (BigInt.from(value) * BigInt.from(numerator) * BigInt.from(2) +
          BigInt.from(denominator)) ~/
      (BigInt.from(denominator) * BigInt.from(2));
  return result.toInt();
}

/// One subscription rule with its normalized burn figures.
///
/// Both figures are in minor units of the rule's own currency — amounts
/// are never converted between currencies.
@immutable
class SubscriptionEntry {
  /// Creates the entry.
  const new({
    required this.rule,
    required this.monthlyMinor,
    required this.yearlyMinor,
  });

  /// The flagged rule.
  final RecurringRule rule;

  /// The rule's amount normalized to a monthly figure (minor units).
  final int monthlyMinor;

  /// The rule's amount normalized to a yearly figure (minor units).
  final int yearlyMinor;
}

/// The assembled subscriptions view: flagged active rules grouped by
/// frequency, per-group and overall burn totals per currency (minor
/// units, never converted), plus the active non-subscription rules so the
/// screen can offer the flag toggle next to them.
@immutable
class SubscriptionsView {
  /// Creates the view.
  const new({
    required this.monthly,
    required this.yearly,
    required this.other,
    required this.otherRules,
    required this.monthlyGroupByCurrency,
    required this.yearlyGroupByCurrency,
    required this.otherGroupByCurrency,
    required this.monthlyBurnByCurrency,
    required this.yearlyBurnByCurrency,
  });

  /// Subscription entries with a monthly cadence.
  final List<SubscriptionEntry> monthly;

  /// Subscription entries with a yearly cadence.
  final List<SubscriptionEntry> yearly;

  /// Subscription entries with a daily or weekly cadence.
  final List<SubscriptionEntry> other;

  /// Active rules that are not flagged as subscriptions.
  final List<RecurringRule> otherRules;

  /// Per-currency sums of [SubscriptionEntry.monthlyMinor] over [monthly].
  final Map<String, int> monthlyGroupByCurrency;

  /// Per-currency sums of [SubscriptionEntry.yearlyMinor] over [yearly].
  final Map<String, int> yearlyGroupByCurrency;

  /// Per-currency sums of [SubscriptionEntry.monthlyMinor] over [other]
  /// (normalized — daily/weekly rules have no single natural unit).
  final Map<String, int> otherGroupByCurrency;

  /// Per-currency sums of [SubscriptionEntry.monthlyMinor] over every
  /// subscription entry — the normalized combined monthly burn.
  final Map<String, int> monthlyBurnByCurrency;

  /// Per-currency sums of [SubscriptionEntry.yearlyMinor] over every
  /// subscription entry — the normalized combined yearly burn.
  final Map<String, int> yearlyBurnByCurrency;

  /// True when there are no active rules at all.
  bool get isEmpty =>
      monthly.isEmpty && yearly.isEmpty && other.isEmpty && otherRules.isEmpty;

  /// True when no active rule is flagged as a subscription.
  bool get hasNoSubscriptions =>
      monthly.isEmpty && yearly.isEmpty && other.isEmpty;
}

/// Builds the subscriptions view from the active rules.
///
/// Only rules with [RecurringRule.isSubscription] become entries, grouped
/// by [RecurrenceFrequency]: monthly and yearly rules get their own
/// groups; daily and weekly rules share the "other" group. Every other
/// active rule lands in [SubscriptionsView.otherRules]. All rule types
/// (expense, income, transfer) are included when flagged — the flag is the
/// source of truth for membership. Entry order follows the input order
/// (the DAO's start-date/name/creation ordering).
SubscriptionsView buildSubscriptionsView(List<RecurringRule> activeRules) {
  final monthly = <SubscriptionEntry>[];
  final yearly = <SubscriptionEntry>[];
  final other = <SubscriptionEntry>[];
  final otherRules = <RecurringRule>[];
  for (final rule in activeRules) {
    if (!rule.isSubscription) {
      otherRules.add(rule);
      continue;
    }
    final entry = SubscriptionEntry(
      rule: rule,
      monthlyMinor: monthlyEquivalentMinor(
        amountMinor: rule.amountMinor,
        frequency: rule.frequency,
        interval: rule.interval,
      ),
      yearlyMinor: yearlyEquivalentMinor(
        amountMinor: rule.amountMinor,
        frequency: rule.frequency,
        interval: rule.interval,
      ),
    );
    switch (rule.frequency) {
      case RecurrenceFrequency.monthly:
        monthly.add(entry);
      case RecurrenceFrequency.yearly:
        yearly.add(entry);
      case RecurrenceFrequency.daily:
      case RecurrenceFrequency.weekly:
        other.add(entry);
    }
  }
  final all = [...monthly, ...yearly, ...other];
  return SubscriptionsView(
    monthly: monthly,
    yearly: yearly,
    other: other,
    otherRules: otherRules,
    monthlyGroupByCurrency: _sumEntries(monthly, (e) => e.monthlyMinor),
    yearlyGroupByCurrency: _sumEntries(yearly, (e) => e.yearlyMinor),
    otherGroupByCurrency: _sumEntries(other, (e) => e.monthlyMinor),
    monthlyBurnByCurrency: _sumEntries(all, (e) => e.monthlyMinor),
    yearlyBurnByCurrency: _sumEntries(all, (e) => e.yearlyMinor),
  );
}

/// Sums [pick] per currency code over [entries].
Map<String, int> _sumEntries(
  List<SubscriptionEntry> entries,
  int Function(SubscriptionEntry) pick,
) {
  final totals = <String, int>{};
  for (final entry in entries) {
    final code = entry.rule.currencyCode;
    totals[code] = (totals[code] ?? 0) + pick(entry);
  }
  return totals;
}
