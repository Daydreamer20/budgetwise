import 'dart:convert';

import 'package:budgetwise/core/database/daos/settings_dao.dart';

/// Settings-table keys owned by the backup feature.
class BackupSettingKeys {
  new _();

  /// Whether automatic backups are enabled (JSON bool).
  ///
  /// The scheduler itself is Phase 6, Task 4; this key is the seam it
  /// will read.
  static const String autoBackupEnabled = 'backup.autoBackupEnabled';

  /// How many automatic backups to keep (JSON int).
  static const String autoBackupKeepCount = 'backup.autoBackupKeepCount';
}

/// Typed access to the backup-related settings.
///
/// Values are stored JSON-encoded in the key-value [SettingsDao]; every
/// read validates and falls back to a safe default so a missing or
/// corrupt row can never break the app. This is the settings seam the
/// Phase 6 Task 4 auto-backup scheduler will read.
class BackupSettings {
  /// Creates the service on the given DAO.
  new(this._dao);

  final SettingsDao _dao;

  /// Default number of automatic backups to keep.
  static const int defaultKeepCount = 4;

  /// Minimum sane keep count.
  static const int minKeepCount = 1;

  /// Maximum sane keep count.
  static const int maxKeepCount = 30;

  /// Whether automatic backups are enabled (default false).
  Future<bool> isAutoBackupEnabled() async {
    final raw = await _dao.getValue(BackupSettingKeys.autoBackupEnabled);
    return _decodeBool(raw) ?? false;
  }

  /// Watches [isAutoBackupEnabled].
  Stream<bool> watchAutoBackupEnabled() {
    return _dao
        .watchValue(BackupSettingKeys.autoBackupEnabled)
        .map((raw) => _decodeBool(raw) ?? false);
  }

  /// Persists the automatic-backup toggle.
  Future<void> setAutoBackupEnabled({required bool enabled}) {
    return _dao.setValue(
      BackupSettingKeys.autoBackupEnabled,
      jsonEncode(enabled),
    );
  }

  /// How many automatic backups to keep (default [defaultKeepCount]).
  Future<int> autoBackupKeepCount() async {
    final raw = await _dao.getValue(BackupSettingKeys.autoBackupKeepCount);
    return _decodeKeepCount(raw);
  }

  /// Watches [autoBackupKeepCount].
  Stream<int> watchAutoBackupKeepCount() {
    return _dao
        .watchValue(BackupSettingKeys.autoBackupKeepCount)
        .map(_decodeKeepCount);
  }

  /// Persists the keep count.
  ///
  /// Throws [ArgumentError] when out of [minKeepCount]..[maxKeepCount].
  Future<void> setAutoBackupKeepCount(int count) {
    if (count < minKeepCount || count > maxKeepCount) {
      throw ArgumentError.value(
        count,
        'count',
        'Must be $minKeepCount..$maxKeepCount',
      );
    }
    return _dao.setValue(
      BackupSettingKeys.autoBackupKeepCount,
      jsonEncode(count),
    );
  }

  bool? _decodeBool(String? raw) {
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is bool ? decoded : null;
    } on Object {
      return null;
    }
  }

  int _decodeKeepCount(String? raw) {
    if (raw == null) return defaultKeepCount;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is int &&
          decoded >= minKeepCount &&
          decoded <= maxKeepCount) {
        return decoded;
      }
    } on Object {
      // Fall through to the default.
    }
    return defaultKeepCount;
  }
}
