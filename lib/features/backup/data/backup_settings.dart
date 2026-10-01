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

  /// The user-chosen auto-backup folder, as a filesystem path (JSON
  /// string, nullable). Null means the default app-internal backups
  /// folder. Phase 6, Task 4.
  static const String autoBackupDirectory = 'backup.autoBackupDirectory';

  /// The auto-backup weekday, 1 = Monday … 7 = Sunday (JSON int).
  /// Phase 6, Task 4.
  static const String autoBackupDayOfWeek = 'backup.autoBackupDayOfWeek';

  /// The auto-backup wall-clock time, minutes since local midnight
  /// (JSON int). Phase 6, Task 4.
  static const String autoBackupTimeMinutes = 'backup.autoBackupTimeMinutes';

  /// When the last automatic backup ran, as UTC epoch milliseconds
  /// (JSON int, nullable). Phase 6, Task 4.
  static const String autoBackupLastRunEpochMs =
      'backup.autoBackupLastRunEpochMs';

  /// When the next automatic backup is due, as UTC epoch milliseconds
  /// (JSON int, nullable). Internal bookkeeping for the due-check —
  /// not a trigger by itself. Phase 6, Task 4.
  static const String autoBackupNextRunEpochMs =
      'backup.autoBackupNextRunEpochMs';

  /// The last automatic-backup failure code (JSON string, nullable),
  /// e.g. `'folderUnwritable'`. Cleared on the next successful run.
  /// Phase 6, Task 4.
  static const String autoBackupLastError = 'backup.autoBackupLastError';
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

  /// Default auto-backup weekday: Sunday (1 = Monday … 7 = Sunday).
  static const int defaultDayOfWeek = DateTime.sunday;

  /// Default auto-backup time: 03:00 local, minutes since midnight.
  static const int defaultTimeMinutes = 3 * 60;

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

  /// The user-chosen auto-backup folder path, or null for the default
  /// app-internal backups folder.
  Future<String?> autoBackupDirectory() async {
    final raw = await _dao.getValue(BackupSettingKeys.autoBackupDirectory);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is String && decoded.isNotEmpty ? decoded : null;
    } on Object {
      return null;
    }
  }

  /// Watches [autoBackupDirectory].
  Stream<String?> watchAutoBackupDirectory() {
    return _dao.watchValue(BackupSettingKeys.autoBackupDirectory).map((raw) {
      if (raw == null) return null;
      try {
        final decoded = jsonDecode(raw);
        return decoded is String && decoded.isNotEmpty ? decoded : null;
      } on Object {
        return null;
      }
    });
  }

  /// Persists the auto-backup folder; null restores the default folder.
  Future<void> setAutoBackupDirectory(String? path) {
    return _dao.setValue(
      BackupSettingKeys.autoBackupDirectory,
      jsonEncode(path),
    );
  }

  /// The auto-backup weekday, 1 = Monday … 7 = Sunday
  /// (default [defaultDayOfWeek]).
  Future<int> autoBackupDayOfWeek() async {
    final raw = await _dao.getValue(BackupSettingKeys.autoBackupDayOfWeek);
    return _decodeDayOfWeek(raw);
  }

  /// Watches [autoBackupDayOfWeek].
  Stream<int> watchAutoBackupDayOfWeek() {
    return _dao
        .watchValue(BackupSettingKeys.autoBackupDayOfWeek)
        .map(_decodeDayOfWeek);
  }

  /// Persists the auto-backup weekday.
  ///
  /// Throws [ArgumentError] when not 1…7.
  Future<void> setAutoBackupDayOfWeek(int dayOfWeek) {
    if (dayOfWeek < DateTime.monday || dayOfWeek > DateTime.sunday) {
      throw ArgumentError.value(
        dayOfWeek,
        'dayOfWeek',
        'Must be 1 (Monday)..7 (Sunday)',
      );
    }
    return _dao.setValue(
      BackupSettingKeys.autoBackupDayOfWeek,
      jsonEncode(dayOfWeek),
    );
  }

  int _decodeDayOfWeek(String? raw) {
    if (raw == null) return defaultDayOfWeek;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is int &&
          decoded >= DateTime.monday &&
          decoded <= DateTime.sunday) {
        return decoded;
      }
    } on Object {
      // Fall through to the default.
    }
    return defaultDayOfWeek;
  }

  /// The auto-backup wall-clock time, minutes since local midnight
  /// (default [defaultTimeMinutes]).
  Future<int> autoBackupTimeMinutes() async {
    final raw = await _dao.getValue(BackupSettingKeys.autoBackupTimeMinutes);
    return _decodeTimeMinutes(raw);
  }

  /// Watches [autoBackupTimeMinutes].
  Stream<int> watchAutoBackupTimeMinutes() {
    return _dao
        .watchValue(BackupSettingKeys.autoBackupTimeMinutes)
        .map(_decodeTimeMinutes);
  }

  /// Persists the auto-backup time.
  ///
  /// Throws [ArgumentError] when not 0…1439.
  Future<void> setAutoBackupTimeMinutes(int minutes) {
    if (minutes < 0 || minutes >= 24 * 60) {
      throw ArgumentError.value(
        minutes,
        'minutes',
        'Must be 0..1439 (minutes since midnight)',
      );
    }
    return _dao.setValue(
      BackupSettingKeys.autoBackupTimeMinutes,
      jsonEncode(minutes),
    );
  }

  int _decodeTimeMinutes(String? raw) {
    if (raw == null) return defaultTimeMinutes;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is int && decoded >= 0 && decoded < 24 * 60) {
        return decoded;
      }
    } on Object {
      // Fall through to the default.
    }
    return defaultTimeMinutes;
  }

  /// When the last automatic backup ran (UTC), or null when never.
  Future<DateTime?> autoBackupLastRun() async {
    return _decodeEpochMs(
      await _dao.getValue(BackupSettingKeys.autoBackupLastRunEpochMs),
    );
  }

  /// Watches [autoBackupLastRun].
  Stream<DateTime?> watchAutoBackupLastRun() {
    return _dao
        .watchValue(BackupSettingKeys.autoBackupLastRunEpochMs)
        .map(_decodeEpochMs);
  }

  /// Persists the last automatic-backup run time (stored as UTC epoch).
  Future<void> setAutoBackupLastRun(DateTime? runAt) {
    return _dao.setValue(
      BackupSettingKeys.autoBackupLastRunEpochMs,
      jsonEncode(runAt?.toUtc().millisecondsSinceEpoch),
    );
  }

  /// When the next automatic backup is due (UTC), or null when unknown.
  Future<DateTime?> autoBackupNextRun() async {
    return _decodeEpochMs(
      await _dao.getValue(BackupSettingKeys.autoBackupNextRunEpochMs),
    );
  }

  /// Watches [autoBackupNextRun].
  Stream<DateTime?> watchAutoBackupNextRun() {
    return _dao
        .watchValue(BackupSettingKeys.autoBackupNextRunEpochMs)
        .map(_decodeEpochMs);
  }

  /// Persists the next automatic-backup due time (stored as UTC epoch);
  /// null clears it.
  Future<void> setAutoBackupNextRun(DateTime? nextRun) {
    return _dao.setValue(
      BackupSettingKeys.autoBackupNextRunEpochMs,
      jsonEncode(nextRun?.toUtc().millisecondsSinceEpoch),
    );
  }

  DateTime? _decodeEpochMs(String? raw) {
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is int && decoded >= 0) {
        return DateTime.fromMillisecondsSinceEpoch(decoded, isUtc: true);
      }
    } on Object {
      // Fall through to null.
    }
    return null;
  }

  /// The last automatic-backup failure code, or null when the last run
  /// succeeded (or none ran yet).
  Future<String?> autoBackupLastError() async {
    final raw = await _dao.getValue(BackupSettingKeys.autoBackupLastError);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is String && decoded.isNotEmpty ? decoded : null;
    } on Object {
      return null;
    }
  }

  /// Watches [autoBackupLastError].
  Stream<String?> watchAutoBackupLastError() {
    return _dao.watchValue(BackupSettingKeys.autoBackupLastError).map((raw) {
      if (raw == null) return null;
      try {
        final decoded = jsonDecode(raw);
        return decoded is String && decoded.isNotEmpty ? decoded : null;
      } on Object {
        return null;
      }
    });
  }

  /// Persists the last automatic-backup failure code; null clears it.
  Future<void> setAutoBackupLastError(String? code) {
    return _dao.setValue(
      BackupSettingKeys.autoBackupLastError,
      jsonEncode(code),
    );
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
