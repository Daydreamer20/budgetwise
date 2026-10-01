import 'package:budgetwise/core/database/tables/budgets.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/budgets/domain/budget_progress.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Localized label for a [BudgetPeriodType].
String budgetPeriodTypeLabel(BudgetPeriodType type, AppLocalizations l10n) {
  switch (type) {
    case BudgetPeriodType.monthly:
      return l10n.budgetPeriodMonthly;
    case BudgetPeriodType.weekly:
      return l10n.budgetPeriodWeekly;
    case BudgetPeriodType.custom:
      return l10n.budgetPeriodOneTime;
  }
}

/// Localized label for a [BudgetScope].
String budgetScopeLabel(BudgetScope scope, AppLocalizations l10n) {
  switch (scope) {
    case BudgetScope.overall:
      return l10n.budgetScopeOverall;
    case BudgetScope.category:
      return l10n.budgetScopeCategory;
    case BudgetScope.group:
      return l10n.budgetScopeGroup;
  }
}

/// Localized label for a [BudgetPacing].
String budgetPacingLabel(BudgetPacing pacing, AppLocalizations l10n) {
  switch (pacing) {
    case BudgetPacing.onTrack:
      return l10n.budgetPacingOnTrack;
    case BudgetPacing.ahead:
      return l10n.budgetPacingAhead;
    case BudgetPacing.behind:
      return l10n.budgetPacingBehind;
    case BudgetPacing.over:
      return l10n.budgetOver;
  }
}

/// The progress-bar color for a [BudgetHealth] (the Task 3 color states).
///
/// - [BudgetHealth.onTrack] → the theme primary (green-teal seed).
/// - [BudgetHealth.warning] → amber/orange.
/// - [BudgetHealth.over] → the theme error red.
Color budgetHealthColor(BudgetHealth health, ThemeData theme) {
  switch (health) {
    case BudgetHealth.onTrack:
      return theme.colorScheme.primary;
    case BudgetHealth.warning:
      return Colors.orange;
    case BudgetHealth.over:
      return theme.colorScheme.error;
  }
}

/// Formats [basisPoints] (10000 = 100%) as a whole-percent display string.
///
/// Rounds half-up on integers only (no doubles): 6850 → `'69%'`.
String formatBasisPointsPercent(int basisPoints) {
  final whole = (basisPoints + 50) ~/ 100;
  return '$whole%';
}

/// Header label for a budget's current [period].
///
/// Monthly budgets show the month name; weekly and one-time budgets show
/// the explicit range. One-time (custom) budgets get the "One-time"
/// prefix so their explicit dates are unmistakable.
String budgetPeriodHeaderLabel(
  DatePeriod period,
  BudgetPeriodType periodType,
  AppLocalizations l10n,
  String localeTag,
) {
  final range = budgetPeriodLabel(period, periodType, l10n, localeTag);
  if (periodType == BudgetPeriodType.custom) {
    return l10n.budgetOneTimeRange(range);
  }
  return range;
}

/// Short label for a budget [period]: the month name for monthly periods,
/// a date range otherwise.
///
/// Monthly budgets anchored on any day of a month-start-day window share
/// the window, so the window's start month names the period.
String budgetPeriodLabel(
  DatePeriod period,
  BudgetPeriodType periodType,
  AppLocalizations l10n,
  String localeTag,
) {
  if (periodType == BudgetPeriodType.monthly) {
    return DateFormat.yMMM(localeTag).format(period.start);
  }
  return l10n.budgetPeriodRange(
    DateFormat.MMMd(localeTag).format(period.start),
    DateFormat.MMMd(localeTag).format(period.end),
  );
}
