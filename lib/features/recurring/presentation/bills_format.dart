import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/recurring/domain/upcoming_bills.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:intl/intl.dart';

/// Localized due-date label for one [BillOccurrence].
///
/// Relative labels for near dates ("Due today", "Due tomorrow", "In
/// 3 days", "2 days overdue"), an absolute date for anything further
/// out, and "Paid" for posted occurrences. Day counts use UTC-midnight
/// diffs so DST transitions can't shift a label by a day.
String billDueLabel({
  required BillOccurrence bill,
  required DateTime now,
  required AppLocalizations l10n,
  required String localeTag,
}) {
  final dueDate = dateOnly(bill.dueDate);
  if (bill.status == BillStatus.paid) {
    return l10n.billsPaidOn(DateFormat.yMMMd(localeTag).format(dueDate));
  }
  final today = dateOnly(now);
  final days = DateTime.utc(
    dueDate.year,
    dueDate.month,
    dueDate.day,
  ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
  if (days < 0) return l10n.billsOverdueByDays(-days);
  if (days == 0) return l10n.billsDueToday;
  if (days == 1) return l10n.billsDueTomorrow;
  if (days <= 7) return l10n.billsDueInDays(days);
  return l10n.billsDueOn(DateFormat.yMMMd(localeTag).format(dueDate));
}
