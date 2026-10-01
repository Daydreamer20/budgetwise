import 'dart:convert';

import 'package:budgetwise/core/database/daos/settings_dao.dart';
import 'package:budgetwise/core/money/currency.dart';

/// Settings-table keys owned by the setup flow.
class SetupSettingKeys {
  new _();

  /// Whether the first-launch setup wizard finished (JSON bool).
  static const String setupCompleted = 'setupCompleted';

  /// ISO 4217 default currency code chosen in the wizard (JSON string).
  static const String defaultCurrency = 'defaultCurrency';

  /// Day of the month (1–31) on which reporting months start (JSON int).
  static const String monthStartDay = 'monthStartDay';
}

/// Typed access to the setup-related settings.
///
/// Values are stored JSON-encoded in the key-value [SettingsDao]; every
/// read validates and falls back to a safe default so a missing or
/// corrupt row can never break the app.
class SetupSettings {
  /// Creates the service on the given DAO.
  new(this._dao);

  final SettingsDao _dao;

  /// Whether the setup wizard has been completed.
  Future<bool> isSetupComplete() async {
    final raw = await _dao.getValue(SetupSettingKeys.setupCompleted);
    return _decodeBool(raw) ?? false;
  }

  /// Watches [isSetupComplete]; emits false while the row is missing.
  Stream<bool> watchSetupComplete() {
    return _dao
        .watchValue(SetupSettingKeys.setupCompleted)
        .map((raw) => _decodeBool(raw) ?? false);
  }

  /// Marks the setup wizard as complete.
  Future<void> setSetupComplete() {
    return _dao.setValue(SetupSettingKeys.setupCompleted, jsonEncode(true));
  }

  /// The default currency code, or `'USD'` when unset/unsupported.
  Future<String> defaultCurrency() async {
    final raw = await _dao.getValue(SetupSettingKeys.defaultCurrency);
    return _decodeCurrency(raw);
  }

  /// Watches [defaultCurrency].
  Stream<String> watchDefaultCurrency() {
    return _dao
        .watchValue(SetupSettingKeys.defaultCurrency)
        .map(_decodeCurrency);
  }

  /// Persists the default currency code.
  ///
  /// Throws [ArgumentError] for an unsupported ISO 4217 code.
  Future<void> setDefaultCurrency(String code) {
    if (!Currencies.isSupported(code)) {
      throw ArgumentError.value(code, 'code', 'Unsupported currency code');
    }
    return _dao.setValue(SetupSettingKeys.defaultCurrency, jsonEncode(code));
  }

  /// The month-start day (1–31), or 1 when unset/invalid.
  Future<int> monthStartDay() async {
    final raw = await _dao.getValue(SetupSettingKeys.monthStartDay);
    return _decodeMonthStartDay(raw);
  }

  /// Watches [monthStartDay].
  Stream<int> watchMonthStartDay() {
    return _dao
        .watchValue(SetupSettingKeys.monthStartDay)
        .map(_decodeMonthStartDay);
  }

  /// Persists the month-start day.
  ///
  /// Throws [RangeError] when [day] is outside 1–31.
  Future<void> setMonthStartDay(int day) {
    RangeError.checkValueInInterval(day, 1, 31, 'day');
    return _dao.setValue(SetupSettingKeys.monthStartDay, jsonEncode(day));
  }

  bool? _decodeBool(String? raw) {
    final value = _decodeJson(raw);
    return value is bool ? value : null;
  }

  String _decodeCurrency(String? raw) {
    final value = _decodeJson(raw);
    if (value is String && Currencies.isSupported(value)) {
      return value;
    }
    return 'USD';
  }

  int _decodeMonthStartDay(String? raw) {
    final value = _decodeJson(raw);
    if (value is int && value >= 1 && value <= 31) {
      return value;
    }
    return 1;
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
