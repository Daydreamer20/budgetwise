import 'dart:convert';

import 'package:budgetwise/core/database/daos/settings_dao.dart';

/// Well-known one-time feature-discovery tip ids.
///
/// Stored as seen-flags in the Settings key-value table (keys are the
/// ids themselves).
class FeatureTipId {
  new _();

  /// First visit to the budgets screen.
  static const String budgets = 'tips.budgetsSeen';

  /// First visit to the reports screen.
  static const String reports = 'tips.reportsSeen';

  /// First visit to the bills screen.
  static const String bills = 'tips.billsSeen';

  /// First time a budget-threshold alert banner appears.
  static const String thresholdAlert = 'tips.thresholdAlertSeen';
}

/// Once-only feature-discovery tips, persisted as seen-flags in the
/// Settings key-value table.
///
/// Follows the SetupSettings/AppSettings pattern: every read validates
/// and falls back to "unseen", so a missing or corrupt row can never
/// break the app (a corrupt flag just re-shows the tip).
class FeatureTips {
  /// Creates the service on the given DAO.
  new(this._dao);

  final SettingsDao _dao;

  /// Whether the tip with [tipId] has been seen (dismissed).
  Future<bool> isSeen(String tipId) async {
    final raw = await _dao.getValue(tipId);
    return _decode(raw);
  }

  /// Watches [isSeen]; emits false while the row is missing.
  Stream<bool> watchSeen(String tipId) {
    return _dao.watchValue(tipId).map(_decode);
  }

  /// Marks the tip with [tipId] as seen so it never shows again.
  Future<void> markSeen(String tipId) {
    return _dao.setValue(tipId, jsonEncode(true));
  }

  bool _decode(String? raw) {
    if (raw == null) return false;
    try {
      return jsonDecode(raw) == true;
    } on FormatException {
      return false;
    }
  }
}
