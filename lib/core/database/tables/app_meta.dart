import 'package:drift/drift.dart';

/// Singleton table holding install-level metadata.
///
/// The table always contains exactly one row with `id = 1`.
class AppMeta extends Table {
  /// Singleton primary key — always 1.
  IntColumn get id => integer()();

  /// Schema version the database was created or last migrated at.
  ///
  /// Informational: Drift tracks the live version separately.
  IntColumn get schemaVersion => integer()();

  /// Whether default categories and settings have been seeded.
  BoolColumn get seededDefaults =>
      boolean().withDefault(const Constant(false))();

  /// Stable per-install identifier (UUID v4, generated on first launch).
  TextColumn get installId => text()();

  @override
  Set<Column> get primaryKey => {id};
}
