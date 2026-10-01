import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/recurring/data/recurring_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The recurring catch-up engine, built on the app database.
///
/// Read (never watched) by the app-start/resume trigger; the engine itself
/// is one-shot per run, not a stream.
final recurringEngineProvider = Provider<RecurringEngine>((ref) {
  return RecurringEngine(ref.watch(appDatabaseProvider));
});

/// Active (unpaused) recurring rules, watched reactively.
///
/// The engine reads the rules one-shot per run; this provider exists so UI
/// (and the pending-confirmations notifier below) reacts to rule changes.
final activeRecurringRulesProvider = StreamProvider<List<RecurringRule>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db.recurringRulesDao.watchActiveRules();
});

/// Ask-first occurrences awaiting confirmation, oldest first.
///
/// Recomputed whenever the active rule set changes. The
/// [PendingRecurringConfirmations] notifier exposes the two user actions —
/// [PendingRecurringConfirmations.confirm] posts the occurrence's
/// transaction, [PendingRecurringConfirmations.dismiss] skips the
/// occurrence permanently; both refresh the list afterwards.
/// (The confirm/edit UI and notification wiring land in later Phase 4
/// tasks; this provider is the seam they build on.)
final pendingRecurringConfirmationsProvider =
    AsyncNotifierProvider<
      PendingRecurringConfirmations,
      List<PendingRecurringConfirmation>
    >(PendingRecurringConfirmations.new);

/// Holds the ask-first pending-confirmations list plus its actions.
///
/// Keep-alive (not auto-dispose): a dismissal or confirmation survives
/// navigation, and the list is only recomputed when the rule set changes
/// or an action refreshes it.
class PendingRecurringConfirmations
    extends AsyncNotifier<List<PendingRecurringConfirmation>> {
  @override
  Future<List<PendingRecurringConfirmation>> build() async {
    // Re-run when rules are added, paused, edited, or deleted.
    ref.watch(activeRecurringRulesProvider);
    return await ref.watch(recurringEngineProvider).pendingConfirmations();
  }

  /// Posts [pending]'s transaction (the confirm action), then refreshes.
  ///
  /// Idempotent: a double confirm leaves exactly one row (the engine's
  /// `INSERT OR IGNORE` against the unique index). The list is recomputed
  /// directly (rather than via [Ref.invalidateSelf]) so callers observe
  /// the refreshed list as soon as the returned future completes.
  Future<void> confirm(PendingRecurringConfirmation pending) async {
    final engine = ref.read(recurringEngineProvider);
    await engine.postOccurrence(rule: pending.rule, dueDate: pending.dueDate);
    state = await AsyncValue.guard(engine.pendingConfirmations);
  }

  /// Skips [pending]'s occurrence permanently (the dismiss action), then
  /// refreshes. The occurrence never resurfaces, even after a restart.
  /// Like [confirm], the refreshed list is visible when the returned
  /// future completes.
  Future<void> dismiss(PendingRecurringConfirmation pending) async {
    final engine = ref.read(recurringEngineProvider);
    await engine.skipOccurrence(
      ruleId: pending.rule.id,
      dueDate: pending.dueDate,
    );
    state = await AsyncValue.guard(engine.pendingConfirmations);
  }
}
