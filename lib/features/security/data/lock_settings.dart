import 'dart:convert';

import 'package:budgetwise/core/database/daos/settings_dao.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Settings-table keys owned by the app-lock feature (Module L).
class LockSettingKeys {
  new _();

  /// Whether the app lock is enabled (JSON bool).
  static const String lockEnabled = 'security.lockEnabled';

  /// Auto-lock delay in minutes (JSON int, one of
  /// [autoLockMinuteOptions]).
  static const String autoLockMinutes = 'security.autoLockMinutes';

  /// Whether biometric unlock is enabled (JSON bool).
  static const String biometricUnlockEnabled =
      'security.biometricUnlockEnabled';
}

/// Supported auto-lock delays in minutes.
///
/// `0` means lock immediately when the app is backgrounded.
const List<int> autoLockMinuteOptions = <int>[0, 1, 5, 15];

/// Default auto-lock delay: lock immediately on backgrounding.
///
/// The most private default — a user who enables the lock gets the
/// strongest behavior until they explicitly relax it.
const int defaultAutoLockMinutes = 0;

/// Thrown for unsupported auto-lock values.
///
/// A dedicated exception (never [ArgumentError]) per the codebase's
/// `avoid_catching_errors` convention.
class LockSettingsException implements Exception {
  /// Creates the exception with [message].
  const new(this.message);

  /// Human-readable reason (a code string, never shown in the UI).
  final String message;

  @override
  String toString() => 'LockSettingsException: $message';
}

/// Typed access to the app-lock settings.
///
/// Values are stored JSON-encoded in the key-value [SettingsDao]; reads
/// validate and fall back to safe defaults so a missing or corrupt row
/// can never break the app. Follows the SetupSettings/PrivacySettings
/// pattern.
class LockSettings {
  /// Creates the service on the given DAO.
  new(this._dao);

  final SettingsDao _dao;

  /// Whether the app lock is currently enabled.
  Future<bool> isLockEnabled() async {
    final raw = await _dao.getValue(LockSettingKeys.lockEnabled);
    return _decodeBool(raw) ?? false;
  }

  /// Persists the lock-enabled flag.
  Future<void> setLockEnabled({required bool enabled}) {
    return _dao.setValue(LockSettingKeys.lockEnabled, jsonEncode(enabled));
  }

  /// Watches [isLockEnabled]; emits false while the row is missing.
  Stream<bool> watchLockEnabled() {
    return _dao
        .watchValue(LockSettingKeys.lockEnabled)
        .map((raw) => _decodeBool(raw) ?? false);
  }

  /// The auto-lock delay in minutes (one of [autoLockMinuteOptions]).
  Future<int> autoLockMinutes() async {
    final raw = await _dao.getValue(LockSettingKeys.autoLockMinutes);
    return _decodeMinutes(raw);
  }

  /// Persists the auto-lock delay; throws [LockSettingsException] for
  /// unsupported values.
  Future<void> setAutoLockMinutes(int minutes) {
    if (!autoLockMinuteOptions.contains(minutes)) {
      throw LockSettingsException('Unsupported auto-lock delay: $minutes');
    }
    return _dao.setValue(LockSettingKeys.autoLockMinutes, jsonEncode(minutes));
  }

  /// Watches [autoLockMinutes]; emits the default while the row is
  /// missing or invalid.
  Stream<int> watchAutoLockMinutes() {
    return _dao.watchValue(LockSettingKeys.autoLockMinutes).map(_decodeMinutes);
  }

  /// Whether biometric unlock is enabled.
  Future<bool> isBiometricUnlockEnabled() async {
    final raw = await _dao.getValue(LockSettingKeys.biometricUnlockEnabled);
    return _decodeBool(raw) ?? false;
  }

  /// Persists the biometric-unlock flag.
  Future<void> setBiometricUnlockEnabled({required bool enabled}) {
    return _dao.setValue(
      LockSettingKeys.biometricUnlockEnabled,
      jsonEncode(enabled),
    );
  }

  /// Watches [isBiometricUnlockEnabled]; emits false while the row is
  /// missing.
  Stream<bool> watchBiometricUnlockEnabled() {
    return _dao
        .watchValue(LockSettingKeys.biometricUnlockEnabled)
        .map((raw) => _decodeBool(raw) ?? false);
  }

  bool? _decodeBool(String? raw) {
    if (raw == null) return null;
    try {
      final value = jsonDecode(raw);
      return value is bool ? value : null;
    } on FormatException {
      return null;
    }
  }

  int _decodeMinutes(String? raw) {
    if (raw == null) return defaultAutoLockMinutes;
    try {
      final value = jsonDecode(raw);
      if (value is int && autoLockMinuteOptions.contains(value)) {
        return value;
      }
    } on FormatException {
      // Falls through to the default below.
    }
    return defaultAutoLockMinutes;
  }
}

/// Typed access to the app-lock settings (Settings table).
///
/// Override [appDatabaseProvider] in tests to point at an in-memory DB.
final Provider<LockSettings> lockSettingsProvider = Provider<LockSettings>(
  (ref) => LockSettings(ref.watch(appDatabaseProvider).settingsDao),
);
