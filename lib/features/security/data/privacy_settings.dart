import 'dart:convert';

import 'package:budgetwise/core/database/daos/settings_dao.dart';

/// Settings-table keys owned by the privacy feature (Module L).
class PrivacySettingKeys {
  new _();

  /// Whether privacy mode hides all money amounts (JSON bool).
  static const String privacyMode = 'privacyMode';
}

/// Typed access to the privacy-mode setting.
///
/// Values are stored JSON-encoded in the key-value [SettingsDao]; reads
/// validate and fall back to `false` so a missing or corrupt row can
/// never break the app. Follows the SetupSettings pattern.
class PrivacySettings {
  /// Creates the service on the given DAO.
  new(this._dao);

  final SettingsDao _dao;

  /// Whether privacy mode is currently on.
  Future<bool> isPrivacyMode() async {
    final raw = await _dao.getValue(PrivacySettingKeys.privacyMode);
    return _decodeBool(raw) ?? false;
  }

  /// Watches [isPrivacyMode]; emits false while the row is missing.
  Stream<bool> watchPrivacyMode() {
    return _dao
        .watchValue(PrivacySettingKeys.privacyMode)
        .map((raw) => _decodeBool(raw) ?? false);
  }

  /// Persists the privacy-mode flag.
  Future<void> setPrivacyMode({required bool enabled}) {
    return _dao.setValue(PrivacySettingKeys.privacyMode, jsonEncode(enabled));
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
}
