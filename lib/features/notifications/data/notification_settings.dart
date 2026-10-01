import 'dart:convert';

import 'package:budgetwise/core/database/daos/settings_dao.dart';
import 'package:budgetwise/features/notifications/data/notification_channels.dart';

/// How often the spending digest fires.
enum DigestFrequency {
  /// Every day at the digest time.
  daily,

  /// Every 7 days at the digest time, rolling from the last scheduled
  /// fire (see `NotificationScheduler.scheduleDigest`).
  weekly,
}

/// Settings-table keys owned by the notifications feature.
class NotificationSettingKeys {
  new _();

  /// Whether the master notification switch is on (JSON bool).
  static const String enabled = 'notificationsEnabled';

  /// Whether bill reminders may be scheduled (JSON bool).
  static const String billReminders = 'notificationsBillReminders';

  /// Whether budget alerts may be scheduled (JSON bool).
  static const String budgetAlerts = 'notificationsBudgetAlerts';

  /// Whether the spending digest may be scheduled (JSON bool).
  static const String digest = 'notificationsDigest';

  /// Whether recurring-posted notices may be scheduled (JSON bool).
  static const String recurringPosted = 'notificationsRecurringPosted';

  /// Whether goal milestone alerts may be scheduled (JSON bool).
  static const String goalMilestones = 'notificationsGoalMilestones';

  /// Whether the weekly automatic-backup reminder may be scheduled
  /// (JSON bool). Phase 6, Task 4 — the backup itself does not need
  /// this; only the reminder notification does.
  static const String autoBackup = 'notificationsAutoBackup';

  /// Fired goal milestones per goal id, as `{"<goalId>": [2500, 5000]}`
  /// (JSON object of int lists). Internal bookkeeping — a milestone
  /// fires once per (goal, milestone) ever, so the set survives app
  /// restarts (see DECISIONS.md).
  static const String goalMilestonesFired = 'notificationsGoalMilestonesFired';

  /// Whether quiet hours are enforced (JSON bool).
  static const String quietHoursEnabled = 'notificationsQuietHoursEnabled';

  /// Quiet-hours start as minutes since local midnight (JSON int).
  static const String quietHoursStart = 'notificationsQuietHoursStart';

  /// Quiet-hours end as minutes since local midnight (JSON int).
  static const String quietHoursEnd = 'notificationsQuietHoursEnd';

  /// Daily digest time as minutes since local midnight (JSON int).
  static const String digestTime = 'notificationsDigestTime';

  /// Digest cadence: `'daily'` or `'weekly'` (JSON string).
  static const String digestFrequency = 'notificationsDigestFrequency';

  /// Fire time of the most recently scheduled digest, as UTC epoch
  /// milliseconds (JSON int, nullable). Internal bookkeeping for the
  /// rolling digest schedule — not shown in the UI.
  static const String digestAnchorEpochMs = 'notificationsDigestAnchorEpochMs';

  /// Days before a bill's due date its reminder fires (JSON int).
  static const String billReminderDaysBefore =
      'notificationsBillReminderDaysBefore';

  /// Bill reminder time as minutes since local midnight (JSON int).
  static const String billReminderTime = 'notificationsBillReminderTime';

  /// The ask-first pending set the summary notification was last shown
  /// for, as `"ruleId|yyyy-MM-dd"` entries (JSON list of strings).
  /// Internal bookkeeping — prevents re-notifying an unchanged set.
  static const String askFirstSummaryShown =
      'notificationsAskFirstSummaryShown';
}

/// Typed access to the notification settings.
///
/// Values are stored JSON-encoded in the key-value [SettingsDao]; every
/// read validates and falls back to a safe default so a missing or
/// corrupt row can never break the app. Follows the same pattern as the
/// setup settings service.
class NotificationSettings {
  /// Creates the service on the given DAO.
  new(this._dao);

  final SettingsDao _dao;

  /// Master switch: whether any notification may be scheduled.
  ///
  /// Defaults to true; the app still cannot notify until the OS
  /// permission is granted (see `requestPermissions`).
  Future<bool> isEnabled() async {
    final raw = await _dao.getValue(NotificationSettingKeys.enabled);
    return _decodeBool(raw) ?? true;
  }

  /// Watches [isEnabled]; emits true while the row is missing.
  Stream<bool> watchEnabled() {
    return _dao
        .watchValue(NotificationSettingKeys.enabled)
        .map((raw) => _decodeBool(raw) ?? true);
  }

  /// Persists the master switch.
  Future<void> setEnabled({required bool enabled}) {
    return _dao.setValue(NotificationSettingKeys.enabled, jsonEncode(enabled));
  }

  /// Whether notifications of [channel] may be scheduled (master AND
  /// the per-type toggle).
  Future<bool> isTypeEnabled(NotificationChannelId channel) async {
    if (!await isEnabled()) {
      return false;
    }
    final raw = await _dao.getValue(_keyFor(channel));
    return _decodeBool(raw) ?? true;
  }

  /// Watches the per-type toggle for [channel] (master switch excluded;
  /// the UI combines both).
  Stream<bool> watchTypeEnabled(NotificationChannelId channel) {
    return _dao
        .watchValue(_keyFor(channel))
        .map((raw) => _decodeBool(raw) ?? true);
  }

  /// Persists the per-type toggle for [channel].
  Future<void> setTypeEnabled(
    NotificationChannelId channel, {
    required bool enabled,
  }) {
    return _dao.setValue(_keyFor(channel), jsonEncode(enabled));
  }

  /// Whether quiet hours are enforced.
  Future<bool> isQuietHoursEnabled() async {
    final raw = await _dao.getValue(NotificationSettingKeys.quietHoursEnabled);
    return _decodeBool(raw) ?? false;
  }

  /// Watches [isQuietHoursEnabled]; emits false while the row is missing.
  Stream<bool> watchQuietHoursEnabled() {
    return _dao
        .watchValue(NotificationSettingKeys.quietHoursEnabled)
        .map((raw) => _decodeBool(raw) ?? false);
  }

  /// Persists the quiet-hours switch.
  Future<void> setQuietHoursEnabled({required bool enabled}) {
    return _dao.setValue(
      NotificationSettingKeys.quietHoursEnabled,
      jsonEncode(enabled),
    );
  }

  /// Quiet-hours start as minutes since local midnight (default 22:00).
  Future<int> quietHoursStart() async {
    final raw = await _dao.getValue(NotificationSettingKeys.quietHoursStart);
    return _decodeMinutes(raw) ?? 22 * 60;
  }

  /// Watches [quietHoursStart].
  Stream<int> watchQuietHoursStart() {
    return _dao
        .watchValue(NotificationSettingKeys.quietHoursStart)
        .map((raw) => _decodeMinutes(raw) ?? 22 * 60);
  }

  /// Quiet-hours end as minutes since local midnight (default 07:00).
  Future<int> quietHoursEnd() async {
    final raw = await _dao.getValue(NotificationSettingKeys.quietHoursEnd);
    return _decodeMinutes(raw) ?? 7 * 60;
  }

  /// Watches [quietHoursEnd].
  Stream<int> watchQuietHoursEnd() {
    return _dao
        .watchValue(NotificationSettingKeys.quietHoursEnd)
        .map((raw) => _decodeMinutes(raw) ?? 7 * 60);
  }

  /// Persists the quiet-hours window (minutes since local midnight).
  ///
  /// Throws [RangeError] when a bound is outside 0–1439.
  Future<void> setQuietHours({
    required int startMinutes,
    required int endMinutes,
  }) {
    RangeError.checkValueInInterval(startMinutes, 0, 1439, 'startMinutes');
    RangeError.checkValueInInterval(endMinutes, 0, 1439, 'endMinutes');
    return Future.wait(<Future<void>>[
      _dao.setValue(
        NotificationSettingKeys.quietHoursStart,
        jsonEncode(startMinutes),
      ),
      _dao.setValue(
        NotificationSettingKeys.quietHoursEnd,
        jsonEncode(endMinutes),
      ),
    ]);
  }

  /// Digest time as minutes since local midnight (default 08:00).
  ///
  /// Persisted here for Task 4, which schedules the digest.
  Future<int> digestTime() async {
    final raw = await _dao.getValue(NotificationSettingKeys.digestTime);
    return _decodeMinutes(raw) ?? 8 * 60;
  }

  /// Watches [digestTime].
  Stream<int> watchDigestTime() {
    return _dao
        .watchValue(NotificationSettingKeys.digestTime)
        .map((raw) => _decodeMinutes(raw) ?? 8 * 60);
  }

  /// Persists the digest time (minutes since local midnight).
  ///
  /// Throws [RangeError] when [minutes] is outside 0–1439.
  Future<void> setDigestTime(int minutes) {
    RangeError.checkValueInInterval(minutes, 0, 1439, 'minutes');
    return _dao.setValue(
      NotificationSettingKeys.digestTime,
      jsonEncode(minutes),
    );
  }

  /// Digest cadence (default [DigestFrequency.daily]).
  Future<DigestFrequency> digestFrequency() async {
    final raw = await _dao.getValue(NotificationSettingKeys.digestFrequency);
    final value = _decodeJson(raw);
    return DigestFrequency.values.asNameMap()[value] ?? DigestFrequency.daily;
  }

  /// Watches [digestFrequency].
  Stream<DigestFrequency> watchDigestFrequency() {
    return _dao.watchValue(NotificationSettingKeys.digestFrequency).map((raw) {
      final value = _decodeJson(raw);
      return DigestFrequency.values.asNameMap()[value] ?? DigestFrequency.daily;
    });
  }

  /// Persists the digest cadence.
  Future<void> setDigestFrequency(DigestFrequency frequency) {
    return _dao.setValue(
      NotificationSettingKeys.digestFrequency,
      jsonEncode(frequency.name),
    );
  }

  /// Fire time of the most recently scheduled digest, or null when no
  /// digest was ever scheduled.
  Future<DateTime?> digestAnchor() async {
    final raw = await _dao.getValue(
      NotificationSettingKeys.digestAnchorEpochMs,
    );
    final value = _decodeJson(raw);
    if (value is int) {
      return DateTime.fromMillisecondsSinceEpoch(value);
    }
    return null;
  }

  /// Persists the digest anchor (the fire time just scheduled).
  Future<void> setDigestAnchor(DateTime fireAt) {
    return _dao.setValue(
      NotificationSettingKeys.digestAnchorEpochMs,
      jsonEncode(fireAt.millisecondsSinceEpoch),
    );
  }

  /// Days before a bill's due date its reminder fires (default 1).
  ///
  /// A global default: the `recurring_rules` table carries no per-rule
  /// reminder offset (see DECISIONS.md), so one setting covers every bill.
  Future<int> billReminderDaysBefore() async {
    final raw = await _dao.getValue(
      NotificationSettingKeys.billReminderDaysBefore,
    );
    final value = _decodeJson(raw);
    if (value is int && value >= 0 && value <= 30) {
      return value;
    }
    return 1;
  }

  /// Watches [billReminderDaysBefore].
  Stream<int> watchBillReminderDaysBefore() {
    return _dao.watchValue(NotificationSettingKeys.billReminderDaysBefore).map((
      raw,
    ) {
      final value = _decodeJson(raw);
      if (value is int && value >= 0 && value <= 30) {
        return value;
      }
      return 1;
    });
  }

  /// Persists the bill reminder offset.
  ///
  /// Throws [RangeError] when [days] is outside 0–30.
  Future<void> setBillReminderDaysBefore(int days) {
    RangeError.checkValueInInterval(days, 0, 30, 'days');
    return _dao.setValue(
      NotificationSettingKeys.billReminderDaysBefore,
      jsonEncode(days),
    );
  }

  /// Bill reminder time as minutes since local midnight (default 09:00).
  Future<int> billReminderTime() async {
    final raw = await _dao.getValue(NotificationSettingKeys.billReminderTime);
    return _decodeMinutes(raw) ?? 9 * 60;
  }

  /// Watches [billReminderTime].
  Stream<int> watchBillReminderTime() {
    return _dao
        .watchValue(NotificationSettingKeys.billReminderTime)
        .map((raw) => _decodeMinutes(raw) ?? 9 * 60);
  }

  /// Persists the bill reminder time (minutes since local midnight).
  ///
  /// Throws [RangeError] when [minutes] is outside 0–1439.
  Future<void> setBillReminderTime(int minutes) {
    RangeError.checkValueInInterval(minutes, 0, 1439, 'minutes');
    return _dao.setValue(
      NotificationSettingKeys.billReminderTime,
      jsonEncode(minutes),
    );
  }

  /// The ask-first pending set the summary notification was last shown
  /// for (`"ruleId|yyyy-MM-dd"` entries, sorted). Empty when the summary
  /// was never shown or the pendings were last empty.
  Future<List<String>> askFirstSummaryShownFor() async {
    final raw = await _dao.getValue(
      NotificationSettingKeys.askFirstSummaryShown,
    );
    final value = _decodeJson(raw);
    if (value is List) {
      return [
        for (final entry in value)
          if (entry is String) entry,
      ];
    }
    return const <String>[];
  }

  /// Persists the ask-first summary's shown-set.
  Future<void> setAskFirstSummaryShownFor(List<String> keys) {
    return _dao.setValue(
      NotificationSettingKeys.askFirstSummaryShown,
      jsonEncode(keys),
    );
  }

  /// The fired goal milestones per goal id (basis points), or empty when
  /// no milestone was ever fired.
  ///
  /// Corrupt rows fall back to empty — at worst a milestone re-fires once
  /// after data corruption, which the tracker's in-memory set then
  /// suppresses for the rest of the session.
  Future<Map<String, Set<int>>> goalMilestonesFired() async {
    final raw = await _dao.getValue(
      NotificationSettingKeys.goalMilestonesFired,
    );
    final value = _decodeJson(raw);
    if (value is Map) {
      final fired = <String, Set<int>>{};
      for (final entry in value.entries) {
        final key = entry.key;
        final list = entry.value;
        if (key is String && list is List) {
          final basisPoints = <int>{
            for (final item in list)
              if (item is int) item,
          };
          if (basisPoints.isNotEmpty) {
            fired[key] = basisPoints;
          }
        }
      }
      return fired;
    }
    return <String, Set<int>>{};
  }

  /// Persists the fired goal milestones.
  Future<void> setGoalMilestonesFired(Map<String, Set<int>> fired) {
    return _dao.setValue(
      NotificationSettingKeys.goalMilestonesFired,
      jsonEncode({
        for (final entry in fired.entries)
          entry.key: entry.value.toList()..sort(),
      }),
    );
  }

  String _keyFor(NotificationChannelId channel) => switch (channel) {
    NotificationChannelId.billReminders =>
      NotificationSettingKeys.billReminders,
    NotificationChannelId.budgetAlerts => NotificationSettingKeys.budgetAlerts,
    NotificationChannelId.digest => NotificationSettingKeys.digest,
    NotificationChannelId.recurringPosted =>
      NotificationSettingKeys.recurringPosted,
    NotificationChannelId.goalMilestones =>
      NotificationSettingKeys.goalMilestones,
    NotificationChannelId.autoBackup => NotificationSettingKeys.autoBackup,
  };

  bool? _decodeBool(String? raw) {
    final value = _decodeJson(raw);
    return value is bool ? value : null;
  }

  int? _decodeMinutes(String? raw) {
    final value = _decodeJson(raw);
    if (value is int && value >= 0 && value < 1440) {
      return value;
    }
    return null;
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
