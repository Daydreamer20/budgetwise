import 'package:budgetwise/features/notifications/data/notification_channels.dart';
import 'package:budgetwise/features/notifications/data/notification_settings.dart';
import 'package:budgetwise/features/notifications/domain/quiet_hours.dart';
import 'package:timezone/timezone.dart' as tz;

/// Decides whether a notification may be scheduled and when it fires.
///
/// The quiet-hours filter lives here — in the service layer, not the UI —
/// so every scheduler (Task 4's bill/budget/digest schedulers) gets it for
/// free. Design decision (see DECISIONS.md): a notification that would
/// fire inside quiet hours is **shifted to the end of quiet hours**, never
/// dropped; notifications whose type is disabled are dropped.
abstract class NotificationSchedulingPolicy {
  /// Whether a notification of [channel] may be scheduled at all
  /// (master switch AND the per-type toggle).
  Future<bool> canSchedule(NotificationChannelId channel);

  /// Resolves the actual fire time: shifts [requested] out of quiet hours
  /// when they are enabled, otherwise returns it unchanged.
  Future<tz.TZDateTime> resolveScheduledTime(tz.TZDateTime requested);
}

/// [NotificationSchedulingPolicy] backed by [NotificationSettings].
class SettingsBackedNotificationPolicy implements NotificationSchedulingPolicy {
  /// Creates the policy on the given settings service.
  const new(this._settings);

  final NotificationSettings _settings;

  @override
  Future<bool> canSchedule(NotificationChannelId channel) {
    return _settings.isTypeEnabled(channel);
  }

  @override
  Future<tz.TZDateTime> resolveScheduledTime(tz.TZDateTime requested) async {
    if (!await _settings.isQuietHoursEnabled()) {
      return requested;
    }
    final start = await _settings.quietHoursStart();
    final end = await _settings.quietHoursEnd();
    return quietHoursEndAfter(requested, start, end);
  }
}
