import 'package:budgetwise/features/notifications/data/notification_channels.dart';
import 'package:budgetwise/features/notifications/data/notification_payload.dart';
import 'package:budgetwise/features/notifications/data/notification_scheduler.dart';
import 'package:budgetwise/features/notifications/data/notifications_service.dart';
import 'package:flutter/foundation.dart';
import 'package:timezone/timezone.dart' as tz;

/// In-memory fake of [NotificationsService]: records schedules so tests
/// can prove scheduling behavior without a device.
///
/// Scheduling replaces any pending notification with the same id —
/// matching the plugin's behavior and the scheduler's id contract (see
/// [NotificationIds]).
class FakeNotificationsService implements NotificationsService {
  /// Every notification recorded by [scheduleNotification].
  final List<RecordedSchedule> scheduled = <RecordedSchedule>[];

  /// The channel texts passed to the last [init] call.
  NotificationChannelTexts? lastChannelTexts;

  /// The tap handler passed to the last [init] call, if any.
  ///
  /// Tests drive it via [simulateTap], which decodes the encoded payload
  /// exactly like [LocalNotificationsService]'s plugin callback does.
  ValueChanged<NotificationPayload?>? capturedTapHandler;

  /// How many times [openAppNotificationSettings] was called.
  int openAppNotificationSettingsCalls = 0;

  /// What [requestPermissions] reports for the notification permission.
  bool permissionGrantResult = true;

  @override
  Future<void> init({
    NotificationChannelTexts? channelTexts,
    ValueChanged<NotificationPayload?>? onNotificationTap,
  }) async {
    lastChannelTexts = channelTexts;
    capturedTapHandler = onNotificationTap;
  }

  /// Simulates a notification tap carrying [encodedPayload].
  ///
  /// Decodes the payload (null on missing/garbage, matching the real
  /// service) and invokes the handler captured at [init]. No-op when no
  /// handler was registered.
  void simulateTap(String? encodedPayload) {
    capturedTapHandler?.call(NotificationPayload.decode(encodedPayload));
  }

  @override
  Future<NotificationPermissionStatus> requestPermissions() async {
    return NotificationPermissionStatus(
      notificationsGranted: permissionGrantResult,
      exactAlarmsGranted: true,
    );
  }

  @override
  Future<void> openAppNotificationSettings() async {
    openAppNotificationSettingsCalls++;
  }

  @override
  Future<void> scheduleNotification({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledAt,
    required NotificationPayload payload,
    required NotificationChannelId channel,
  }) async {
    scheduled.removeWhere((s) => s.id == id);
    scheduled.add(
      RecordedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledAt: scheduledAt,
        payload: payload,
        channel: channel,
      ),
    );
  }

  @override
  Future<void> cancelNotification(int id) async {
    scheduled.removeWhere((s) => s.id == id);
  }

  @override
  Future<void> cancelAll() async {
    scheduled.clear();
  }
}

/// A single notification recorded by [FakeNotificationsService].
class RecordedSchedule {
  /// Creates a recorded schedule.
  const new({
    required this.id,
    required this.title,
    required this.body,
    required this.scheduledAt,
    required this.payload,
    required this.channel,
  });

  /// The notification id.
  final int id;

  /// The notification title.
  final String title;

  /// The notification body.
  final String body;

  /// When the notification is due to fire.
  final tz.TZDateTime scheduledAt;

  /// The tap payload.
  final NotificationPayload payload;

  /// The channel it was scheduled on.
  final NotificationChannelId channel;
}
