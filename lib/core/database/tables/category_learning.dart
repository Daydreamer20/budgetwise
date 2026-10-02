import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:drift/drift.dart';

/// The local frequency model for auto-categorization (Phase 8, Task 2).
///
/// One row per (normalized payee keyword, category): [corrections] counts
/// how many times the user explicitly chose that category for that keyword
/// instead of the suggested one (a "correction"). The quick-add sheet
/// surfaces a learned suggestion once a count reaches 3 corrections (the
/// threshold is defined as `autoCategorizationCorrectionThreshold` in the
/// AI domain layer).
///
/// Counts saturate at 100 corrections so a changed preference can overtake
/// a stale one and the table stays bounded; there is no time decay (see
/// DECISIONS.md). Everything is on-device: no row ever leaves the phone.
class CategoryLearning extends Table {
  /// Normalized payee/note key (lowercased, alphanumeric-only).
  TextColumn get keyword => text()();

  /// The corrected category id.
  ///
  /// Plain reference like the transactions table's category reference:
  /// deleting a category that still has learned rows fails the same way it
  /// does for transactions, keeping one consistent rule across the schema.
  TextColumn get categoryId => text().references(Categories, #id)();

  /// How many corrections were recorded for this (keyword, category) pair.
  IntColumn get corrections => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {keyword, categoryId};
}
