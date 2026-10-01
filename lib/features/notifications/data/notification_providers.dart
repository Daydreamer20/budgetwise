import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/notifications/data/notification_channels.dart';
import 'package:budgetwise/features/notifications/data/notification_policy.dart';
import 'package:budgetwise/features/notifications/data/notification_settings.dart';
import 'package:budgetwise/features/notifications/data/notifications_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

/// Typed access to the notification settings (Settings table).
final Provider<NotificationSettings> notificationSettingsProvider =
    Provider<NotificationSettings>(
      (ref) => NotificationSettings(ref.watch(appDatabaseProvider).settingsDao),
    );

/// The scheduling policy: toggle gating + quiet-hours shifting.
final Provider<NotificationSchedulingPolicy> notificationPolicyProvider =
    Provider<NotificationSchedulingPolicy>(
      (ref) => SettingsBackedNotificationPolicy(
        ref.watch(notificationSettingsProvider),
      ),
    );

/// The raw plugin instance (overridable in tests).
final Provider<FlutterLocalNotificationsPlugin> notificationPluginProvider =
    Provider<FlutterLocalNotificationsPlugin>(
      (ref) => FlutterLocalNotificationsPlugin(),
    );

/// The app's [NotificationsService].
///
/// Override with a fake in tests via `overrideWithValue`.
final Provider<NotificationsService> notificationsServiceProvider =
    Provider<NotificationsService>(
      (ref) => LocalNotificationsService(
        plugin: ref.watch(notificationPluginProvider),
        policy: ref.watch(notificationPolicyProvider),
      ),
    );

/// Master notification switch; true while the row is missing.
final StreamProvider<bool> notificationsEnabledProvider = StreamProvider<bool>((
  ref,
) {
  return ref.watch(notificationSettingsProvider).watchEnabled();
});

/// Per-type toggle, parameterized by channel; true while the row is
/// missing. The notifications UI combines this with the master switch
/// (see `notificationsEnabledProvider`).
final StreamProviderFamily<bool, NotificationChannelId>
notificationTypeEnabledProvider =
    StreamProvider.family<bool, NotificationChannelId>((ref, channel) {
      return ref.watch(notificationSettingsProvider).watchTypeEnabled(channel);
    });

/// Whether quiet hours are enforced; false while the row is missing.
final StreamProvider<bool> quietHoursEnabledProvider = StreamProvider<bool>((
  ref,
) {
  return ref.watch(notificationSettingsProvider).watchQuietHoursEnabled();
});

/// Quiet-hours start, minutes since local midnight (default 22:00).
final StreamProvider<int> quietHoursStartProvider = StreamProvider<int>((ref) {
  return ref.watch(notificationSettingsProvider).watchQuietHoursStart();
});

/// Quiet-hours end, minutes since local midnight (default 07:00).
final StreamProvider<int> quietHoursEndProvider = StreamProvider<int>((ref) {
  return ref.watch(notificationSettingsProvider).watchQuietHoursEnd();
});

/// Digest time, minutes since local midnight (default 08:00).
final StreamProvider<int> digestTimeProvider = StreamProvider<int>((ref) {
  return ref.watch(notificationSettingsProvider).watchDigestTime();
});

/// Digest cadence (default [DigestFrequency.daily]).
final StreamProvider<DigestFrequency> digestFrequencyProvider =
    StreamProvider<DigestFrequency>((ref) {
      return ref.watch(notificationSettingsProvider).watchDigestFrequency();
    });

/// Days before a bill's due date its reminder fires (default 1).
final StreamProvider<int> billReminderDaysBeforeProvider = StreamProvider<int>((
  ref,
) {
  return ref.watch(notificationSettingsProvider).watchBillReminderDaysBefore();
});

/// Bill reminder time, minutes since local midnight (default 09:00).
final StreamProvider<int> billReminderTimeProvider = StreamProvider<int>((ref) {
  return ref.watch(notificationSettingsProvider).watchBillReminderTime();
});
