import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/recurring_rules.dart';
import 'package:budgetwise/core/database/tables/recurring_skipped_occurrences.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/recurring/domain/schedule_generator.dart';
import 'package:flutter/foundation.dart';

/// One occurrence of an ask-first rule awaiting user confirmation.
///
/// [dueDate] is the schedule date (date-only); the UI's confirm/edit flow
/// (a later task) may post the transaction on a different occurredAt date.
@immutable
class PendingRecurringConfirmation {
  /// Creates a pending confirmation for [rule] on [dueDate].
  const new({required this.rule, required this.dueDate});

  /// The rule the occurrence belongs to.
  final RecurringRule rule;

  /// The schedule date of the occurrence (date-only).
  final DateTime dueDate;
}

/// The outcome of one [RecurringEngine.runCatchUp] pass.
@immutable
class RecurringEngineRun {
  /// Creates the run summary.
  const new({required this.postedCount, required this.pendingCount});

  /// Occurrences posted in this run (auto-post rules).
  final int postedCount;

  /// Ask-first occurrences found due but left for confirmation.
  final int pendingCount;
}

/// Catch-up engine for recurring rules.
///
/// On app start and on resume, [runCatchUp] evaluates every active rule at
/// the current time: auto-post rules get one transaction per missed
/// occurrence; ask-first rules get nothing posted — their due occurrences
/// are surfaced through [pendingConfirmations] for the UI to confirm or
/// dismiss.
///
/// Occurrence state is derived from posted `transactions` rows (the
/// `recurringRuleId` + `dueDate` columns), never from a mutable counter on
/// the rule:
///
/// * Auto-post: `missedOccurrences` runs since the rule's last processed
///   date — the maximum posted `dueDate` (soft-deleted postings count, so
///   a deliberately deleted occurrence is never re-posted), or the day
///   before `startDate` when nothing was posted yet.
/// * Ask-first: candidates run over the rule's full history (from
///   `startDate`), minus posted dates, minus dismissed dates. Full history
///   — not the watermark — because confirmations may land out of order: a
///   watermark at the newest confirmed date would silently drop older,
///   still-unconfirmed occurrences.
///
/// Idempotency rests on the unique ([Transactions.recurringRuleId],
/// [Transactions.dueDate]) index: every occurrence insert is
/// `INSERT OR IGNORE`, so two engine runs racing on the same occurrence
/// (the double-open race) produce exactly one row. Dismissed occurrences
/// are recorded in [RecurringSkippedOccurrences] and never resurface.
///
/// A rule failure never aborts the run: each rule is processed inside its
/// own try/catch and failures are logged via [debugPrint].
class RecurringEngine {
  /// Creates the engine on the given database.
  const new(this._db);

  final AppDatabase _db;

  /// Runs catch-up for every active rule at [now] (defaults to now).
  ///
  /// Auto-post rules post one transaction per missed occurrence; ask-first
  /// rules only contribute to [RecurringEngineRun.pendingCount]. Never
  /// throws: per-rule failures are logged and skipped.
  Future<RecurringEngineRun> runCatchUp({DateTime? now}) async {
    final effectiveNow = now ?? DateTime.now();
    var posted = 0;
    var pending = 0;
    final rules = await _db.recurringRulesDao.getRules();
    for (final rule in rules) {
      try {
        final result = await _processRule(rule, effectiveNow);
        posted += result.postedCount;
        pending += result.pendingCount;
      } on Object catch (e) {
        debugPrint('RecurringEngine: rule ${rule.id} failed: $e');
      }
    }
    return RecurringEngineRun(postedCount: posted, pendingCount: pending);
  }

  /// Ask-first occurrences due at [now] (defaults to now), oldest first.
  ///
  /// Nothing is posted; each entry is a (rule, due date) pair for the UI's
  /// confirm/dismiss actions ([postOccurrence]/[skipOccurrence]).
  Future<List<PendingRecurringConfirmation>> pendingConfirmations({
    DateTime? now,
  }) async {
    final effectiveNow = now ?? DateTime.now();
    final pendings = <PendingRecurringConfirmation>[];
    final rules = await _db.recurringRulesDao.getRules();
    for (final rule in rules) {
      if (rule.mode != RecurringMode.askFirst) continue;
      pendings.addAll(await _pendingForRule(rule, effectiveNow));
    }
    // Stable sort: oldest due date first, DAO order breaks ties.
    pendings.sort((a, b) => a.dueDate.compareTo(b.dueDate));
    return pendings;
  }

  /// Posts the transaction for one ask-first occurrence (the confirm action).
  ///
  /// Idempotent: confirming twice (or racing a concurrent engine run)
  /// leaves exactly one row thanks to `INSERT OR IGNORE`. Returns true when
  /// this call inserted the row. Returns false — without posting — when the
  /// occurrence is not postable (see [_isPostable]).
  Future<bool> postOccurrence({
    required RecurringRule rule,
    required DateTime dueDate,
  }) async {
    if (!await _isPostable(rule)) return false;
    return await _db.transactionsDao.insertRecurringOccurrence(
      type: rule.type,
      amountMinor: rule.amountMinor,
      currencyCode: rule.currencyCode,
      accountId: rule.accountId,
      toAccountId: rule.toAccountId,
      categoryId: rule.categoryId,
      payee: rule.payee,
      note: rule.note,
      dueDate: dueDate,
      recurringRuleId: rule.id,
    );
  }

  /// Dismisses one ask-first occurrence permanently (the skip action).
  ///
  /// The date is recorded in [RecurringSkippedOccurrences]; the engine will
  /// never surface or post it again. Idempotent.
  Future<void> skipOccurrence({
    required String ruleId,
    required DateTime dueDate,
  }) {
    return _db.recurringRulesDao.skipOccurrence(
      ruleId: ruleId,
      dueDate: dueDate,
    );
  }

  Future<RecurringEngineRun> _processRule(
    RecurringRule rule,
    DateTime now,
  ) async {
    if (rule.mode == RecurringMode.askFirst) {
      final pendings = await _pendingForRule(rule, now);
      return RecurringEngineRun(postedCount: 0, pendingCount: pendings.length);
    }
    if (!await _isPostable(rule)) {
      return const RecurringEngineRun(postedCount: 0, pendingCount: 0);
    }
    final lastProcessed = await _lastProcessedDate(rule);
    final missed = ScheduleGenerator.missedOccurrences(
      schedule: _scheduleOf(rule),
      lastRunAt: lastProcessed,
      now: now,
    );
    final skipped = await _db.recurringRulesDao.getSkippedDates(rule.id);
    var posted = 0;
    for (final date in missed) {
      final day = dateOnly(date);
      if (skipped.contains(day)) continue;
      if (await _post(rule, day)) posted++;
    }
    return RecurringEngineRun(postedCount: posted, pendingCount: 0);
  }

  /// Ask-first pendings for one rule: full history minus posted minus skipped.
  Future<List<PendingRecurringConfirmation>> _pendingForRule(
    RecurringRule rule,
    DateTime now,
  ) async {
    final candidates = ScheduleGenerator.missedOccurrences(
      schedule: _scheduleOf(rule),
      lastRunAt: dayBefore(dateOnly(rule.startDate)),
      now: now,
    );
    final posted = await _db.transactionsDao.getPostedDueDates(rule.id);
    final postedSet = posted.map(dateOnly).toSet();
    final skipped = await _db.recurringRulesDao.getSkippedDates(rule.id);
    return [
      for (final date in candidates)
        if (!postedSet.contains(dateOnly(date)) &&
            !skipped.contains(dateOnly(date)))
          PendingRecurringConfirmation(rule: rule, dueDate: dateOnly(date)),
    ];
  }

  Future<bool> _post(RecurringRule rule, DateTime day) {
    return _db.transactionsDao.insertRecurringOccurrence(
      type: rule.type,
      amountMinor: rule.amountMinor,
      currencyCode: rule.currencyCode,
      accountId: rule.accountId,
      toAccountId: rule.toAccountId,
      categoryId: rule.categoryId,
      payee: rule.payee,
      note: rule.note,
      dueDate: day,
      recurringRuleId: rule.id,
    );
  }

  /// The last processed date for an auto-post rule: the maximum posted
  /// `dueDate` (soft-deleted postings count), or the day before `startDate`
  /// when nothing was posted yet. An occurrence due on this date counts as
  /// processed, which is what makes repeated runs idempotent at the date
  /// level on top of the unique index.
  Future<DateTime> _lastProcessedDate(RecurringRule rule) async {
    final posted = await _db.transactionsDao.getPostedDueDates(rule.id);
    if (posted.isEmpty) return dayBefore(dateOnly(rule.startDate));
    return posted.reduce((a, b) => a.isAfter(b) ? a : b);
  }

  /// Whether the engine may post occurrences for [rule].
  ///
  /// Public so UI (e.g. the upcoming-bills screen) can gate the "mark
  /// paid" action on the same rule the engine uses: cross-currency
  /// recurring transfers and rules pointing at a missing account are
  /// never posted.
  ///
  /// Cross-currency recurring transfers are skipped: the rule template
  /// carries no exchange rate, and posting one would break balance math
  /// (the balance use case throws on a rate-less cross-currency transfer).
  /// A rule pointing at a deleted account is skipped too. Either way the
  /// reason is logged and the run continues with the next rule.
  Future<bool> isPostable(RecurringRule rule) => _isPostable(rule);

  /// Engine-side postability check (see [isPostable]).
  Future<bool> _isPostable(RecurringRule rule) async {
    if (rule.type != TransactionType.transfer) return true;
    final from = await _db.accountsDao.getAccount(rule.accountId);
    final toId = rule.toAccountId;
    final to = toId == null ? null : await _db.accountsDao.getAccount(toId);
    if (from == null || to == null) {
      debugPrint(
        'RecurringEngine: rule ${rule.id} references a missing account; '
        'occurrence skipped',
      );
      return false;
    }
    if (from.currencyCode != to.currencyCode) {
      debugPrint(
        'RecurringEngine: cross-currency recurring transfers are not '
        'supported (rule ${rule.id}); occurrence skipped',
      );
      return false;
    }
    return true;
  }

  static RecurrenceSchedule _scheduleOf(RecurringRule rule) {
    return RecurrenceSchedule(
      frequency: rule.frequency,
      interval: rule.interval,
      startDate: rule.startDate,
      endDate: rule.endDate,
      maxOccurrences: rule.maxOccurrences,
    );
  }
}
