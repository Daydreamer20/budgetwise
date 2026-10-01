import 'package:budgetwise/core/database/tables/recurring_rules.dart';
import 'package:budgetwise/l10n/app_localizations.dart';

/// Localized cadence label for a recurring rule.
///
/// A plain frequency word for interval 1 ("Monthly"); "Every N" plus the
/// unit otherwise (e.g. a biweekly rule reads "Every 2 weeks"). Pure
/// string selection — no amounts, so privacy mode needs no handling.
String subscriptionCadenceLabel({
  required RecurrenceFrequency frequency,
  required int interval,
  required AppLocalizations l10n,
}) {
  if (interval <= 1) {
    return switch (frequency) {
      RecurrenceFrequency.daily => l10n.subDaily,
      RecurrenceFrequency.weekly => l10n.subWeekly,
      RecurrenceFrequency.monthly => l10n.subMonthly,
      RecurrenceFrequency.yearly => l10n.subYearly,
    };
  }
  return switch (frequency) {
    RecurrenceFrequency.daily => l10n.subEveryNDays(interval),
    RecurrenceFrequency.weekly => l10n.subEveryNWeeks(interval),
    RecurrenceFrequency.monthly => l10n.subEveryNMonths(interval),
    RecurrenceFrequency.yearly => l10n.subEveryNYears(interval),
  };
}
