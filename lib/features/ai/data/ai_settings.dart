import 'dart:convert';

import 'package:budgetwise/core/database/daos/settings_dao.dart';

/// Settings-table keys owned by the AI features (PLAN.md Phase 8).
class AiSettingKeys {
  new _();

  /// Whether receipt scanning is offered in the quick-add sheet
  /// (JSON bool, default true).
  static const String receiptScanEnabled = 'ai.receiptScanEnabled';

  /// Whether auto-categorization suggests categories in the quick-add
  /// sheet and learns from corrections (JSON bool, default true).
  static const String autoCategorizationEnabled =
      'ai.autoCategorizationEnabled';

  /// Whether natural-language quick-add is offered in the quick-add sheet
  /// (JSON bool, default true).
  static const String nlQuickAddEnabled = 'ai.nlQuickAddEnabled';

  /// Whether smart insights (anomaly detection + monthly summary) are
  /// shown on the reports screen (JSON bool, default true).
  static const String insightsV2Enabled = 'ai.insightsV2Enabled';
}

/// Typed access to the AI feature flags.
///
/// Stored JSON-encoded in the key-value [SettingsDao]; reads validate and
/// fall back to safe defaults, following the SetupSettings pattern. No
/// schema change is needed for a new flag.
class AiSettings {
  /// Creates the service on the given DAO.
  new(this._dao);

  final SettingsDao _dao;

  /// Whether receipt scanning is enabled (default true when unset/invalid).
  Future<bool> isReceiptScanEnabled() async {
    final raw = await _dao.getValue(AiSettingKeys.receiptScanEnabled);
    return _decodeBool(raw) ?? true;
  }

  /// Watches [isReceiptScanEnabled]; emits true while the row is missing.
  Stream<bool> watchReceiptScanEnabled() {
    return _dao
        .watchValue(AiSettingKeys.receiptScanEnabled)
        .map((raw) => _decodeBool(raw) ?? true);
  }

  /// Persists the receipt-scan flag.
  Future<void> setReceiptScanEnabled({required bool enabled}) {
    return _dao.setValue(AiSettingKeys.receiptScanEnabled, jsonEncode(enabled));
  }

  /// Whether auto-categorization is enabled (default true when
  /// unset/invalid).
  Future<bool> isAutoCategorizationEnabled() async {
    final raw = await _dao.getValue(AiSettingKeys.autoCategorizationEnabled);
    return _decodeBool(raw) ?? true;
  }

  /// Watches [isAutoCategorizationEnabled]; emits true while the row is
  /// missing.
  Stream<bool> watchAutoCategorizationEnabled() {
    return _dao
        .watchValue(AiSettingKeys.autoCategorizationEnabled)
        .map((raw) => _decodeBool(raw) ?? true);
  }

  /// Persists the auto-categorization flag.
  Future<void> setAutoCategorizationEnabled({required bool enabled}) {
    return _dao.setValue(
      AiSettingKeys.autoCategorizationEnabled,
      jsonEncode(enabled),
    );
  }

  /// Whether natural-language quick-add is enabled (default true when
  /// unset/invalid).
  Future<bool> isNlQuickAddEnabled() async {
    final raw = await _dao.getValue(AiSettingKeys.nlQuickAddEnabled);
    return _decodeBool(raw) ?? true;
  }

  /// Watches [isNlQuickAddEnabled]; emits true while the row is missing.
  Stream<bool> watchNlQuickAddEnabled() {
    return _dao
        .watchValue(AiSettingKeys.nlQuickAddEnabled)
        .map((raw) => _decodeBool(raw) ?? true);
  }

  /// Persists the natural-language quick-add flag.
  Future<void> setNlQuickAddEnabled({required bool enabled}) {
    return _dao.setValue(AiSettingKeys.nlQuickAddEnabled, jsonEncode(enabled));
  }

  /// Whether smart insights are shown on the reports screen (default
  /// true when unset/invalid).
  Future<bool> isInsightsV2Enabled() async {
    final raw = await _dao.getValue(AiSettingKeys.insightsV2Enabled);
    return _decodeBool(raw) ?? true;
  }

  /// Watches [isInsightsV2Enabled]; emits true while the row is missing.
  Stream<bool> watchInsightsV2Enabled() {
    return _dao
        .watchValue(AiSettingKeys.insightsV2Enabled)
        .map((raw) => _decodeBool(raw) ?? true);
  }

  /// Persists the smart-insights flag.
  Future<void> setInsightsV2Enabled({required bool enabled}) {
    return _dao.setValue(AiSettingKeys.insightsV2Enabled, jsonEncode(enabled));
  }

  bool? _decodeBool(String? raw) {
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is bool ? decoded : null;
    } on FormatException {
      return null;
    }
  }
}
