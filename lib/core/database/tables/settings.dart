import 'package:drift/drift.dart';

/// Key-value store for structured app settings.
///
/// Values are JSON-encoded strings; a typed wrapper lands in Phase 1.
class Settings extends Table {
  /// Setting key, e.g. `currency`.
  TextColumn get key => text()();

  /// JSON-encoded setting value.
  TextColumn get valueText => text()();

  @override
  Set<Column> get primaryKey => {key};
}
