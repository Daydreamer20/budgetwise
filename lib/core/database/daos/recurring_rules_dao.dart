import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/recurring_rules.dart';
import 'package:budgetwise/core/database/tables/recurring_skipped_occurrences.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

part 'recurring_rules_dao.g.dart';

/// Data access for [RecurringRules]: reactive streams plus CRUD.
///
/// Rows are written through the recurring service, which validates the
/// draft (positive amount, supported currency, account/category existence,
/// per-type field rules, schedule bounds) before calling here; the DAO
/// itself does no domain validation. It also owns the
/// [RecurringSkippedOccurrences] table — dismissed ask-first occurrences —
/// which the recurring engine reads and writes.
@DriftAccessor(tables: [RecurringRules, RecurringSkippedOccurrences])
class RecurringRulesDao extends DatabaseAccessor<AppDatabase>
    with _$RecurringRulesDaoMixin {
  /// Creates the DAO on the given database.
  new(super.attachedDatabase);

  /// Watches rules ordered by start date, then name, then creation time.
  ///
  /// Inactive (paused) rules are excluded unless [includeInactive] is true.
  Stream<List<RecurringRule>> watchRules({bool includeInactive = false}) {
    final query = select(recurringRules)
      ..orderBy([
        (r) => OrderingTerm.asc(r.startDate),
        (r) => OrderingTerm.asc(r.name),
        (r) => OrderingTerm.asc(r.createdAt),
      ])
      ..where((r) {
        if (includeInactive) return const Constant(true);
        return r.isActive.equals(true);
      });
    return query.watch();
  }

  /// Watches the active (unpaused) rules — the set the engine evaluates.
  Stream<List<RecurringRule>> watchActiveRules() => watchRules();

  /// One-shot fetch of rules ordered like [watchRules].
  ///
  /// Inactive (paused) rules are excluded unless [includeInactive] is true.
  Future<List<RecurringRule>> getRules({bool includeInactive = false}) {
    final query = select(recurringRules)
      ..orderBy([
        (r) => OrderingTerm.asc(r.startDate),
        (r) => OrderingTerm.asc(r.name),
        (r) => OrderingTerm.asc(r.createdAt),
      ])
      ..where((r) {
        if (includeInactive) return const Constant(true);
        return r.isActive.equals(true);
      });
    return query.get();
  }

  /// Watches the rule with [id]; emits null when it does not exist.
  Stream<RecurringRule?> watchRuleById(String id) {
    return (select(
      recurringRules,
    )..where((r) => r.id.equals(id))).watchSingleOrNull();
  }

  /// One-shot fetch of the rule with [id]; null when it does not exist.
  Future<RecurringRule?> getRule(String id) {
    return (select(
      recurringRules,
    )..where((r) => r.id.equals(id))).getSingleOrNull();
  }

  /// Inserts a rule row and returns its generated UUID.
  ///
  /// Callers must validate the draft first (the recurring service does).
  Future<String> createRule({
    required TransactionType type,
    required int amountMinor,
    required String currencyCode,
    required String accountId,
    required RecurrenceFrequency frequency,
    required DateTime startDate,
    required RecurringMode mode,
    String? name,
    String? toAccountId,
    String? categoryId,
    String? payee,
    String? note,
    int interval = 1,
    DateTime? endDate,
    int? maxOccurrences,
    bool isActive = true,
    bool isSubscription = false,
  }) async {
    final id = const Uuid().v4();
    await into(recurringRules).insert(
      RecurringRulesCompanion.insert(
        id: id,
        name: Value(name),
        type: type,
        amountMinor: amountMinor,
        currencyCode: currencyCode,
        accountId: accountId,
        toAccountId: Value(toAccountId),
        categoryId: Value(categoryId),
        payee: Value(payee),
        note: Value(note),
        frequency: frequency,
        interval: Value(interval),
        startDate: startDate,
        endDate: Value(endDate),
        maxOccurrences: Value(maxOccurrences),
        mode: mode,
        isActive: Value(isActive),
        isSubscription: Value(isSubscription),
      ),
    );
    return id;
  }

  /// Rewrites the rule with [id] from [companion].
  ///
  /// [RecurringRules.updatedAt] is always refreshed to now.
  Future<void> updateRule(String id, RecurringRulesCompanion companion) async {
    await (update(recurringRules)..where((r) => r.id.equals(id))).write(
      companion.copyWith(updatedAt: Value(DateTime.now())),
    );
  }

  /// Activates or deactivates (pauses) the rule with [id].
  Future<void> setRuleActive(String id, {required bool active}) async {
    await (update(recurringRules)..where((r) => r.id.equals(id))).write(
      RecurringRulesCompanion(
        isActive: Value(active),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Flags or unflags the rule with [id] as a subscription.
  ///
  /// Flagged active rules appear in the subscriptions view; the flag has
  /// no effect on the engine or the bills screen.
  Future<void> setRuleSubscription(
    String id, {
    required bool isSubscription,
  }) async {
    await (update(recurringRules)..where((r) => r.id.equals(id))).write(
      RecurringRulesCompanion(
        isSubscription: Value(isSubscription),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Hard-deletes the rule with [id].
  ///
  /// Transactions already posted from the rule keep their `recurringRuleId`
  /// link; it simply stops resolving to a rule.
  Future<void> deleteRule(String id) async {
    await (delete(recurringRules)..where((r) => r.id.equals(id))).go();
  }

  /// The occurrence dates dismissed ("skip") for [ruleId].
  ///
  /// Returned as date-only values; empty when nothing was skipped.
  Future<Set<DateTime>> getSkippedDates(String ruleId) async {
    final rows = await (select(
      recurringSkippedOccurrences,
    )..where((s) => s.ruleId.equals(ruleId))).get();
    return {for (final row in rows) dateOnly(row.dueDate)};
  }

  /// Records a dismissed occurrence for [ruleId] on [dueDate].
  ///
  /// Idempotent: the composite primary key plus `INSERT OR IGNORE` makes a
  /// repeated skip a no-op. The time component of [dueDate] is stripped.
  Future<void> skipOccurrence({
    required String ruleId,
    required DateTime dueDate,
  }) async {
    await into(recurringSkippedOccurrences).insert(
      RecurringSkippedOccurrencesCompanion.insert(
        ruleId: ruleId,
        dueDate: dateOnly(dueDate),
      ),
      mode: InsertMode.insertOrIgnore,
    );
  }
}
