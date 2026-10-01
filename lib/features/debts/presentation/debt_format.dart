import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/debts.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/debts/domain/debt_overdue.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Localized label for a [DebtDirection].
String debtDirectionLabel(DebtDirection direction, AppLocalizations l10n) =>
    switch (direction) {
      DebtDirection.lent => l10n.debtLent,
      DebtDirection.borrowed => l10n.debtBorrowed,
    };

/// Icon for a [DebtDirection]: money flowing out to the counterparty
/// (lent) or in from them (borrowed).
IconData debtDirectionIcon(DebtDirection direction) => switch (direction) {
  DebtDirection.lent => Icons.north_east,
  DebtDirection.borrowed => Icons.south_west,
};

/// Localized label for a [DebtStatus].
String debtStatusLabel(DebtStatus status, AppLocalizations l10n) =>
    switch (status) {
      DebtStatus.open => l10n.debtStatusOpen,
      DebtStatus.closed => l10n.debtStatusClosed,
    };

/// Localized due-date label for a debt.
///
/// Relative for overdue debts ("2 days overdue", using the UTC-midnight
/// day count so DST can't shift it), "Due today" when the due date is
/// today, an absolute date for future due dates, and the no-due-date
/// fallback. Closed debts show their due date as a plain date (they are
/// never overdue).
String debtDueLabel({
  required Debt debt,
  required DateTime now,
  required AppLocalizations l10n,
  required String localeTag,
}) {
  final dueDate = debt.dueDate;
  if (dueDate == null) {
    return l10n.debtNoDueDateLabel;
  }
  final formatted = DateFormat.yMMMd(localeTag).format(dateOnly(dueDate));
  final overdueDays = debtOverdueDays(debt, now: now);
  if (overdueDays > 0) {
    return l10n.debtOverdueByDays(overdueDays);
  }
  final today = dateOnly(now);
  if (dateOnly(dueDate).isAtSameMomentAs(today)) {
    return l10n.debtDueToday;
  }
  return l10n.debtDueOn(formatted);
}
