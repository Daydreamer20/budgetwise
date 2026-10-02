import 'dart:convert';

import 'package:budgetwise/core/database/daos/settings_dao.dart';
import 'package:budgetwise/core/money/number_format_override.dart';
import 'package:budgetwise/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// Settings-table keys owned by the general app preferences (Module A).
class AppSettingKeys {
  new _();

  /// Theme mode as `'system'`, `'light'`, or `'dark'` (JSON string).
  static const String themeMode = 'app.themeMode';

  /// Whether Material You dynamic colors are applied (JSON bool).
  static const String dynamicColorEnabled = 'app.dynamicColorEnabled';

  /// Theme seed color as a 32-bit ARGB int (JSON int).
  static const String seedColor = 'app.seedColor';

  /// The user's profile name (JSON string, may be empty).
  static const String profileName = 'app.profileName';

  /// BCP 47 language tag overriding the system locale, or null to
  /// follow the system (JSON string or null).
  static const String localeOverride = 'app.localeOverride';

  /// Number-format override as a [NumberFormatOption] name (JSON string).
  static const String numberFormat = 'app.numberFormat';

  /// Whether charts use the color-blind-safe palette (JSON bool).
  static const String colorBlindSafeCharts = 'app.colorBlindSafeCharts';

  /// Whether haptic feedback is enabled (JSON bool, default true).
  static const String hapticsEnabled = 'app.hapticsEnabled';
}

/// Typed access to the general app preferences.
///
/// Values are stored JSON-encoded in the key-value [SettingsDao]; every
/// read validates and falls back to a safe default so a missing or
/// corrupt row can never break the app. Follows the SetupSettings
/// pattern.
class AppSettings {
  /// Creates the service on the given DAO.
  new(this._dao);

  final SettingsDao _dao;

  /// The theme mode, or [ThemeMode.system] when unset/invalid.
  Future<ThemeMode> themeMode() async {
    final raw = await _dao.getValue(AppSettingKeys.themeMode);
    return _decodeThemeMode(raw);
  }

  /// Watches [themeMode].
  Stream<ThemeMode> watchThemeMode() {
    return _dao.watchValue(AppSettingKeys.themeMode).map(_decodeThemeMode);
  }

  /// Persists the theme mode.
  Future<void> setThemeMode(ThemeMode mode) {
    return _dao.setValue(AppSettingKeys.themeMode, jsonEncode(mode.name));
  }

  /// Whether dynamic (Material You) colors are applied.
  ///
  /// Defaults to true, preserving the pre-settings behavior where the
  /// wallpaper colors were always honored on Android 12+.
  Future<bool> isDynamicColorEnabled() async {
    final raw = await _dao.getValue(AppSettingKeys.dynamicColorEnabled);
    return _decodeBool(raw) ?? true;
  }

  /// Watches [isDynamicColorEnabled]; emits true while the row is missing.
  Stream<bool> watchDynamicColorEnabled() {
    return _dao
        .watchValue(AppSettingKeys.dynamicColorEnabled)
        .map((raw) => _decodeBool(raw) ?? true);
  }

  /// Persists the dynamic-color toggle.
  Future<void> setDynamicColorEnabled({required bool enabled}) {
    return _dao.setValue(
      AppSettingKeys.dynamicColorEnabled,
      jsonEncode(enabled),
    );
  }

  /// The theme seed color, or [kSeedColor] when unset/invalid.
  Future<Color> seedColor() async {
    final raw = await _dao.getValue(AppSettingKeys.seedColor);
    return _decodeSeedColor(raw);
  }

  /// Watches [seedColor].
  Stream<Color> watchSeedColor() {
    return _dao.watchValue(AppSettingKeys.seedColor).map(_decodeSeedColor);
  }

  /// Persists the theme seed color.
  Future<void> setSeedColor(Color color) {
    return _dao.setValue(
      AppSettingKeys.seedColor,
      jsonEncode(color.toARGB32()),
    );
  }

  /// The profile name (trimmed), or `''` when unset.
  Future<String> profileName() async {
    final raw = await _dao.getValue(AppSettingKeys.profileName);
    final value = _decodeJson(raw);
    return value is String ? value : '';
  }

  /// Watches [profileName].
  Stream<String> watchProfileName() {
    return _dao.watchValue(AppSettingKeys.profileName).map((raw) {
      final value = _decodeJson(raw);
      return value is String ? value : '';
    });
  }

  /// Persists the profile name (stored trimmed).
  Future<void> setProfileName(String name) {
    return _dao.setValue(AppSettingKeys.profileName, jsonEncode(name.trim()));
  }

  /// The locale-override language tag, or null to follow the system.
  ///
  /// The tag is returned as stored; callers resolve it against
  /// `AppLocalizations.supportedLocales` (an unsupported or malformed
  /// tag resolves to null there).
  Future<String?> localeOverride() async {
    final raw = await _dao.getValue(AppSettingKeys.localeOverride);
    final value = _decodeJson(raw);
    return value is String && value.isNotEmpty ? value : null;
  }

  /// Watches [localeOverride].
  Stream<String?> watchLocaleOverride() {
    return _dao.watchValue(AppSettingKeys.localeOverride).map((raw) {
      final value = _decodeJson(raw);
      return value is String && value.isNotEmpty ? value : null;
    });
  }

  /// Persists the locale override (null = follow the system locale).
  Future<void> setLocaleOverride(String? languageTag) {
    final tag = languageTag?.trim();
    return _dao.setValue(
      AppSettingKeys.localeOverride,
      jsonEncode(tag != null && tag.isNotEmpty ? tag : null),
    );
  }

  /// The number-format override, or [NumberFormatOption.followLocale]
  /// when unset/invalid.
  Future<NumberFormatOption> numberFormatOption() async {
    final raw = await _dao.getValue(AppSettingKeys.numberFormat);
    return _decodeNumberFormat(raw);
  }

  /// Watches [numberFormatOption].
  Stream<NumberFormatOption> watchNumberFormatOption() {
    return _dao
        .watchValue(AppSettingKeys.numberFormat)
        .map(_decodeNumberFormat);
  }

  /// Persists the number-format override.
  Future<void> setNumberFormatOption(NumberFormatOption option) {
    return _dao.setValue(AppSettingKeys.numberFormat, jsonEncode(option.name));
  }

  /// Whether charts use the color-blind-safe palette instead of the
  /// theme-derived colors. Defaults to false.
  Future<bool> isColorBlindSafeCharts() async {
    final raw = await _dao.getValue(AppSettingKeys.colorBlindSafeCharts);
    return _decodeBool(raw) ?? false;
  }

  /// Watches [isColorBlindSafeCharts]; emits false while the row is
  /// missing.
  Stream<bool> watchColorBlindSafeCharts() {
    return _dao
        .watchValue(AppSettingKeys.colorBlindSafeCharts)
        .map((raw) => _decodeBool(raw) ?? false);
  }

  /// Persists the color-blind-safe charts toggle.
  Future<void> setColorBlindSafeCharts({required bool enabled}) {
    return _dao.setValue(
      AppSettingKeys.colorBlindSafeCharts,
      jsonEncode(enabled),
    );
  }

  /// Whether haptic feedback is enabled.
  ///
  /// Defaults to true, so the feature works out of the box until the
  /// user turns it off in settings.
  Future<bool> isHapticsEnabled() async {
    final raw = await _dao.getValue(AppSettingKeys.hapticsEnabled);
    return _decodeBool(raw) ?? true;
  }

  /// Watches [isHapticsEnabled]; emits true while the row is missing.
  Stream<bool> watchHapticsEnabled() {
    return _dao
        .watchValue(AppSettingKeys.hapticsEnabled)
        .map((raw) => _decodeBool(raw) ?? true);
  }

  /// Persists the haptics toggle.
  Future<void> setHapticsEnabled({required bool enabled}) {
    return _dao.setValue(AppSettingKeys.hapticsEnabled, jsonEncode(enabled));
  }

  ThemeMode _decodeThemeMode(String? raw) {
    final value = _decodeJson(raw);
    if (value is String) {
      return ThemeMode.values.asNameMap()[value] ?? ThemeMode.system;
    }
    return ThemeMode.system;
  }

  Color _decodeSeedColor(String? raw) {
    final value = _decodeJson(raw);
    if (value is int) {
      return Color(value);
    }
    return kSeedColor;
  }

  NumberFormatOption _decodeNumberFormat(String? raw) {
    final value = _decodeJson(raw);
    if (value is String) {
      return NumberFormatOption.values.asNameMap()[value] ??
          NumberFormatOption.followLocale;
    }
    return NumberFormatOption.followLocale;
  }

  bool? _decodeBool(String? raw) {
    final value = _decodeJson(raw);
    return value is bool ? value : null;
  }

  Object? _decodeJson(String? raw) {
    if (raw == null) return null;
    try {
      return jsonDecode(raw);
    } on FormatException {
      return null;
    }
  }
}
