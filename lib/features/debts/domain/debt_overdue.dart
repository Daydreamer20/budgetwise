import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/debts.dart';
import 'package:budgetwise/core/utils/periods.dart';

/// Pure overdue logic for person debts.
///
/// A debt is overdue when it is still [DebtStatus.open], has a due date,
/// and that due date is strictly before today. Closed debts are never
/// overdue — closing a debt resolves it regardless of the due date (see
/// DECISIONS.md). Comparisons use date-only local midnights, consistent
/// with the bills screen's day-diff convention.

/// Whether [debt] is overdue relative to [now] (defaults to
/// `DateTime.now()`).
bool isDebtOverdue(Debt debt, {DateTime? now}) {
  if (debt.status != DebtStatus.open) {
    return false;
  }
  final dueDate = debt.dueDate;
  if (dueDate == null) {
    return false;
  }
  return dateOnly(dueDate).isBefore(dateOnly(now ?? DateTime.now()));
}

/// Whole days [debt]'s due date is past, relative to [now].
///
/// Returns 0 when the debt is not overdue. The UTC-midnight diff keeps
/// the count DST-safe (same convention as `billDueLabel`).
int debtOverdueDays(Debt debt, {DateTime? now}) {
  if (!isDebtOverdue(debt, now: now)) {
    return 0;
  }
  final dueDate = dateOnly(debt.dueDate!);
  final today = dateOnly(now ?? DateTime.now());
  return DateTime.utc(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime.utc(dueDate.year, dueDate.month, dueDate.day)).inDays;
}
