import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/recurring_rules.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/recurring/domain/schedule_generator.dart';
import 'package:meta/meta.dart';

/// How far the upcoming-bills screen looks, in days.
///
/// The window is symmetric: overdue occurrences are considered back to
/// [billsWindowDays] days ago (ask-first rules use their full history
/// instead — every unconfirmed occurrence is an explicit user obligation),
/// and upcoming occurrences are listed up to [billsWindowDays] days ahead.
const int billsWindowDays = 30;

/// Display status of one bill occurrence on the upcoming-bills screen.
enum BillStatus {
  /// Due before today, neither posted nor skipped.
  overdue,

  /// Due today or within the coming [billsWindowDays] days, neither posted
  /// nor skipped.
  upcoming,

  /// A transaction was posted for this (rule, due date) pair.
  paid,
}

/// One occurrence of a recurring rule as shown on the upcoming-bills
/// screen.
///
/// Occurrences are derived, never stored: [dueDate] comes from the
/// [ScheduleGenerator] and [status] from the posted/skipped sets the data
/// layer passes to [buildBillOccurrences].
@immutable
class BillOccurrence {
  /// Creates a bill occurrence.
  const new({
    required this.rule,
    required this.dueDate,
    required this.status,
    required this.canMarkPaid,
  });

  /// The rule the occurrence belongs to.
  final RecurringRule rule;

  /// The schedule date of the occurrence (date-only).
  final DateTime dueDate;

  /// Whether the occurrence is overdue, upcoming, or already paid.
  final BillStatus status;

  /// Whether the "mark paid" action is offered for this occurrence.
  ///
  /// False for paid occurrences (nothing to do) and for occurrences of
  /// rules the engine cannot post (cross-currency transfers, missing
  /// accounts) — posting those would break balance math, so the UI must
  /// not offer it.
  final bool canMarkPaid;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BillOccurrence &&
          rule.id == other.rule.id &&
          dueDate == other.dueDate &&
          status == other.status &&
          canMarkPaid == other.canMarkPaid;

  @override
  int get hashCode => Object.hash(rule.id, dueDate, status, canMarkPaid);

  @override
  String toString() =>
      'BillOccurrence(rule: ${rule.id}, dueDate: $dueDate, '
      'status: $status, canMarkPaid: $canMarkPaid)';
}

/// Builds the bill occurrences for [rules] at [now].
///
/// For every rule the schedule is expanded over the bills window —
/// [dayBefore] today back to the overdue bound, and today forward
/// [billsWindowDays] days — and each occurrence is classified:
///
/// * in [skippedDueDatesByRule] → dropped (permanently dismissed);
/// * due before today and not posted → [BillStatus.overdue] (a posted
///   past occurrence is history — it lives in the transaction list, so
///   it is dropped here rather than shown as paid);
/// * due today or later and in [postedDueDatesByRule] →
///   [BillStatus.paid];
/// * otherwise → [BillStatus.upcoming].
///
/// The overdue bound is the rule's [RecurringRule.startDate] for ask-first
/// rules (an unconfirmed occurrence never stops being owed) and
/// [billsWindowDays] days back for auto-post rules (catch-up posts every
/// postable past occurrence, so anything still unposted there is an
/// engine-level skip, bounded to keep the list finite).
///
/// [postedDueDatesByRule] / [skippedDueDatesByRule] map rule ids to
/// date-only sets; [postableRuleIds] holds the ids of rules the engine is
/// allowed to post (cross-currency transfers and missing-account rules
/// are excluded) and drives [BillOccurrence.canMarkPaid]. Dates are
/// normalized with [dateOnly], so callers may pass sets with or without
/// time components.
///
/// Returns occurrences ordered overdue (oldest first), then upcoming
/// (oldest first), then paid (oldest first) — the screen renders one
/// section per status in this order.
List<BillOccurrence> buildBillOccurrences({
  required List<RecurringRule> rules,
  required Map<String, Set<DateTime>> postedDueDatesByRule,
  required Map<String, Set<DateTime>> skippedDueDatesByRule,
  required Set<String> postableRuleIds,
  required DateTime now,
}) {
  final today = dateOnly(now);
  final windowEnd = addDays(today, billsWindowDays);
  final overdue = <BillOccurrence>[];
  final upcoming = <BillOccurrence>[];
  final paid = <BillOccurrence>[];

  for (final rule in rules) {
    final schedule = RecurrenceSchedule(
      frequency: rule.frequency,
      interval: rule.interval,
      startDate: rule.startDate,
      endDate: rule.endDate,
      maxOccurrences: rule.maxOccurrences,
    );
    final posted =
        postedDueDatesByRule[rule.id]?.map(dateOnly).toSet() ??
        const <DateTime>{};
    final skipped =
        skippedDueDatesByRule[rule.id]?.map(dateOnly).toSet() ??
        const <DateTime>{};
    final postable = postableRuleIds.contains(rule.id);

    void add(DateTime day, BillStatus status) {
      final occurrence = BillOccurrence(
        rule: rule,
        dueDate: day,
        status: status,
        canMarkPaid: postable && status != BillStatus.paid,
      );
      switch (status) {
        case BillStatus.overdue:
          overdue.add(occurrence);
        case BillStatus.upcoming:
          upcoming.add(occurrence);
        case BillStatus.paid:
          paid.add(occurrence);
      }
    }

    final overdueFrom = rule.mode == RecurringMode.askFirst
        ? dateOnly(rule.startDate)
        : addDays(today, -billsWindowDays);
    for (final day in ScheduleGenerator.occurrencesBetween(
      schedule,
      from: overdueFrom,
      to: dayBefore(today),
    )) {
      if (posted.contains(day) || skipped.contains(day)) continue;
      add(day, BillStatus.overdue);
    }
    for (final day in ScheduleGenerator.occurrencesBetween(
      schedule,
      from: today,
      to: windowEnd,
    )) {
      if (skipped.contains(day)) continue;
      add(day, posted.contains(day) ? BillStatus.paid : BillStatus.upcoming);
    }
  }

  int byDate(BillOccurrence a, BillOccurrence b) =>
      a.dueDate.compareTo(b.dueDate);
  overdue.sort(byDate);
  upcoming.sort(byDate);
  paid.sort(byDate);
  return [...overdue, ...upcoming, ...paid];
}
