import 'package:budgetwise/core/database/tables/recurring_rules.dart';
import 'package:drift/drift.dart';

/// Occurrence dates the user dismissed ("skip") for ask-first rules.
///
/// The recurring engine excludes these dates from pending confirmations
/// and from auto-post catch-up, permanently — a dismissed occurrence never
/// resurfaces, even after an app restart. The composite primary key makes
/// recording a skip idempotent.
///
/// Rows are never updated. Deleting the rule orphans its rows harmlessly:
/// the engine only reads skips for active rules, and the composite key
/// carries no foreign-key delete cascade by design (posted transactions
/// keep their `recurringRuleId` link after a rule delete too).
class RecurringSkippedOccurrences extends Table {
  /// The recurring rule the skipped occurrence belongs to.
  TextColumn get ruleId => text().references(RecurringRules, #id)();

  /// The skipped occurrence date (date-only, local midnight).
  DateTimeColumn get dueDate => dateTime()();

  /// When the skip was recorded.
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {ruleId, dueDate};
}
