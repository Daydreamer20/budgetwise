import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/settings.dart';
import 'package:drift/drift.dart';

part 'settings_dao.g.dart';

/// Key-value access to the [Settings] table.
///
/// Values are opaque strings; typed interpretation (JSON decoding,
/// validation, defaults) lives in the setup feature, so this DAO stays a
/// thin persistence layer.
@DriftAccessor(tables: [Settings])
class SettingsDao extends DatabaseAccessor<AppDatabase>
    with _$SettingsDaoMixin {
  /// Creates the DAO on the attached database.
  new(super.attachedDatabase);

  /// Returns the raw value stored under [key], or null when unset.
  Future<String?> getValue(String key) async {
    final row = await (select(
      settings,
    )..where((s) => s.key.equals(key))).getSingleOrNull();
    return row?.valueText;
  }

  /// Watches the raw value stored under [key]; emits null when unset.
  Stream<String?> watchValue(String key) {
    return (select(settings)..where((s) => s.key.equals(key)))
        .watchSingleOrNull()
        .map((row) => row?.valueText);
  }

  /// Stores [value] under [key], replacing any existing row.
  Future<void> setValue(String key, String value) {
    return into(settings).insertOnConflictUpdate(
      SettingsCompanion.insert(key: key, valueText: value),
    );
  }

  /// Removes the row stored under [key]; a no-op when unset.
  Future<void> deleteValue(String key) {
    return (delete(settings)..where((s) => s.key.equals(key))).go();
  }
}
