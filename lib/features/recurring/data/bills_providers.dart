import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/recurring/data/recurring_providers.dart';
import 'package:budgetwise/features/recurring/domain/upcoming_bills.dart';
import 'package:budgetwise/features/transactions/data/transactions_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Bill occurrences for every active recurring rule: overdue, upcoming
/// (next [billsWindowDays] days), and paid, oldest first per status.
///
/// Recomputed whenever the rule set changes or any transaction lands
/// (a posted occurrence flips to paid). The [UpcomingBills] notifier
/// exposes the "mark paid" action; both the action and the engine's
/// catch-up keep the ask-first pending-confirmations provider in sync.
final upcomingBillsProvider =
    AsyncNotifierProvider<UpcomingBills, List<BillOccurrence>>(
      UpcomingBills.new,
    );

/// Holds the upcoming-bills list plus the "mark paid" action.
///
/// Keep-alive (not auto-dispose): the list survives navigation, and the
/// watched streams recompute it when the underlying data changes.
class UpcomingBills extends AsyncNotifier<List<BillOccurrence>> {
  @override
  Future<List<BillOccurrence>> build() async {
    // Refresh triggers only — the values are re-read one-shot below so
    // the assembly sees a consistent snapshot.
    ref
      ..watch(activeRecurringRulesProvider)
      ..watch(transactionsStreamProvider);
    return await _assemble();
  }

  /// Marks [bill] paid: posts its transaction through the engine, then
  /// refreshes the list.
  ///
  /// Posting writes the transaction with this occurrence's
  /// [BillOccurrence.dueDate] and the rule id, which both links the
  /// transaction to the rule and suppresses the occurrence: the unique
  /// (rule, due date) index makes the engine treat it as resolved, so
  /// catch-up never posts it again. Idempotent — a double tap (or a race
  /// with the engine) leaves exactly one row.
  ///
  /// Returns true when this call inserted the transaction. The refreshed
  /// list is visible when the returned future completes.
  Future<bool> markPaid(BillOccurrence bill) async {
    final engine = ref.read(recurringEngineProvider);
    final posted = await engine.postOccurrence(
      rule: bill.rule,
      dueDate: bill.dueDate,
    );
    state = await AsyncValue.guard(_assemble);
    // An ask-first confirmation is also a pending confirmation resolving.
    ref.invalidate(pendingRecurringConfirmationsProvider);
    return posted;
  }

  Future<List<BillOccurrence>> _assemble() async {
    final db = ref.read(appDatabaseProvider);
    final engine = ref.read(recurringEngineProvider);
    final rules = await db.recurringRulesDao.getRules();
    final postedByRule = <String, Set<DateTime>>{};
    final skippedByRule = <String, Set<DateTime>>{};
    final postableRuleIds = <String>{};
    for (final rule in rules) {
      postedByRule[rule.id] = (await db.transactionsDao.getPostedDueDates(
        rule.id,
      )).map(dateOnly).toSet();
      skippedByRule[rule.id] = await db.recurringRulesDao.getSkippedDates(
        rule.id,
      );
      if (await engine.isPostable(rule)) postableRuleIds.add(rule.id);
    }
    return buildBillOccurrences(
      rules: rules,
      postedDueDatesByRule: postedByRule,
      skippedDueDatesByRule: skippedByRule,
      postableRuleIds: postableRuleIds,
      now: DateTime.now(),
    );
  }
}
