import 'package:budgetwise/features/notifications/data/notification_channels.dart';
import 'package:budgetwise/features/notifications/data/notification_payload.dart';
import 'package:budgetwise/features/notifications/data/notification_policy.dart';
import 'package:budgetwise/features/notifications/data/notification_timezone.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

/// Result of [NotificationsService.requestPermissions].
@immutable
class NotificationPermissionStatus {
  /// Creates a permission status.
  const new({
    required this.notificationsGranted,
    required this.exactAlarmsGranted,
  });

  /// Whether the app may post notifications (Android 13+ runtime
  /// permission / iOS alert permission).
  final bool notificationsGranted;

  /// Whether the app may schedule exact alarms (Android 12+).
  ///
  /// Always true on iOS (no such concept); on Android the service falls
  /// back to inexact scheduling when this is false.
  final bool exactAlarmsGranted;
}

/// Schedules and cancels local notifications.
///
/// The seam Task 8's mocked-plugin tests program against: tests use a
/// fake implementation, production uses [LocalNotificationsService].
/// Notification firing itself cannot be tested on this VM — see
/// CONTEXT.md for the device-verified vs test-verified split.
abstract class NotificationsService {
  /// Initializes the plugin and the timezone database.
  ///
  /// [channelTexts] provides the localized Android channel names; when
  /// omitted, channels are (re)created with the English fallback the
  /// first time a notification is scheduled. Idempotent.
  ///
  /// [onNotificationTap] fires when the user taps a notification, with
  /// the decoded payload (null when the payload is missing or
  /// unparseable — the handler should open the dashboard then). The app
  /// passes a callback that navigates via `routeForPayload`; tests pass
  /// their own or assert on the captured callback.
  Future<void> init({
    NotificationChannelTexts? channelTexts,
    ValueChanged<NotificationPayload?>? onNotificationTap,
  });

  /// Runs the platform permission flows: Android 13+ `POST_NOTIFICATIONS`
  /// runtime request, Android 12+ exact-alarm permission check/request,
  /// iOS alert/badge/sound request.
  Future<NotificationPermissionStatus> requestPermissions();

  /// Opens the OS notification settings for this app, so the user can
  /// re-grant a denied permission manually.
  Future<void> openAppNotificationSettings();

  /// Schedules one notification.
  ///
  /// The policy ([NotificationSchedulingPolicy]) drops the request when
  /// the master switch or the channel's toggle is off, and shifts
  /// [scheduledAt] to the end of quiet hours when it would fire inside
  /// them. Uses exact alarms when the OS granted them, inexact otherwise.
  Future<void> scheduleNotification({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledAt,
    required NotificationPayload payload,
    required NotificationChannelId channel,
  });

  /// Cancels the scheduled notification with [id].
  Future<void> cancelNotification(int id);

  /// Cancels every scheduled notification.
  Future<void> cancelAll();
}

/// [NotificationsService] backed by `flutter_local_notifications`.
class LocalNotificationsService implements NotificationsService {
  /// Creates the service on the given plugin and scheduling policy.
  new({required this._plugin, required this._policy});

  final FlutterLocalNotificationsPlugin _plugin;
  final NotificationSchedulingPolicy _policy;

  bool _pluginInitialized = false;
  NotificationChannelTexts _channelTexts =
      const NotificationChannelTexts.fallback();
  ValueChanged<NotificationPayload?>? _onNotificationTap;

  @override
  Future<void> init({
    NotificationChannelTexts? channelTexts,
    ValueChanged<NotificationPayload?>? onNotificationTap,
  }) async {
    // The tap handler is (re)set on every init call, even when the
    // plugin itself was already initialized.
    _onNotificationTap = onNotificationTap;
    if (!_pluginInitialized) {
      await _initPlugin();
      _pluginInitialized = true;
    }
    if (channelTexts != null) {
      _channelTexts = channelTexts;
    }
    await _ensureChannels();
  }

  /// Plugin init + timezone database setup.
  ///
  /// iOS permissions are NOT requested here (the init settings pass
  /// `request*Permission: false`) — the permission prompt belongs to the
  /// explicit [requestPermissions] flow, triggered from the settings UI.
  Future<void> _initPlugin() async {
    // Shared helper: pins tz.local to the device timezone once per
    // process (no-op when the scheduler ran first).
    await ensureLocalTimeZone();
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    // Permissions are requested explicitly via requestPermissions(), not
    // implicitly at startup.
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestSoundPermission: false,
      requestBadgePermission: false,
    );
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );
    await _plugin.initialize(
      settings: initSettings,
      // Tap → decode the payload and hand it to the registered handler
      // (the app navigates via `routeForPayload`). With no handler the
      // tap is logged so a silent no-op is visible during development.
      onDidReceiveNotificationResponse: (response) {
        final tap = _onNotificationTap;
        if (tap != null) {
          tap(NotificationPayload.decode(response.payload));
        } else {
          debugPrint(
            'NotificationsService: notification tapped (payload: '
            '${response.payload})',
          );
        }
      },
    );
  }

  /// Creates the four Android notification channels (idempotent).
  Future<void> _ensureChannels() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) {
      return;
    }
    for (final channel in NotificationChannelId.values) {
      await android.createNotificationChannel(
        AndroidNotificationChannel(
          channel.channelId,
          _channelTexts.nameFor(channel),
          description: _channelTexts.descriptionFor(channel),
          importance: channel.isTimeSensitive
              ? Importance.high
              : Importance.defaultImportance,
        ),
      );
    }
  }

  @override
  Future<NotificationPermissionStatus> requestPermissions() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final notificationsGranted =
          await android?.requestNotificationsPermission() ?? false;
      var exactGranted =
          await android?.canScheduleExactNotifications() ?? false;
      if (!exactGranted) {
        exactGranted = await android?.requestExactAlarmsPermission() ?? false;
      }
      return NotificationPermissionStatus(
        notificationsGranted: notificationsGranted,
        exactAlarmsGranted: exactGranted,
      );
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      final granted =
          await ios?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
      return NotificationPermissionStatus(
        notificationsGranted: granted,
        exactAlarmsGranted: true,
      );
    }
    return const NotificationPermissionStatus(
      notificationsGranted: false,
      exactAlarmsGranted: false,
    );
  }

  @override
  Future<void> openAppNotificationSettings() async {
    await _plugin.openAppNotificationSettings();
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
    if (!await _policy.canSchedule(channel)) {
      return;
    }
    final fireAt = await _policy.resolveScheduledTime(scheduledAt);
    await _ensureChannels();
    final exact = await _canScheduleExact();
    final androidDetails = AndroidNotificationDetails(
      channel.channelId,
      _channelTexts.nameFor(channel),
      channelDescription: _channelTexts.descriptionFor(channel),
      importance: channel.isTimeSensitive
          ? Importance.high
          : Importance.defaultImportance,
      priority: channel.isTimeSensitive
          ? Priority.high
          : Priority.defaultPriority,
    );
    const darwinDetails = DarwinNotificationDetails();
    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: fireAt,
      notificationDetails: NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
      ),
      // Documented fallback: without the exact-alarm grant the schedule
      // still lands, just inexact (Task 4's engine re-checks on app open).
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      payload: payload.encode(),
    );
  }

  /// Whether exact alarms may be used on this device.
  ///
  /// Android 12+: requires the `SCHEDULE_EXACT_ALARM` grant (checked via
  /// the plugin). Other platforms: exact scheduling is always available.
  Future<bool> _canScheduleExact() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return true;
    }
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.canScheduleExactNotifications() ?? false;
  }

  @override
  Future<void> cancelNotification(int id) => _plugin.cancel(id: id);

  @override
  Future<void> cancelAll() => _plugin.cancelAll();
}
