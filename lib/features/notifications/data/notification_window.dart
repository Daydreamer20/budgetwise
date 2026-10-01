import 'package:budgetwise/features/notifications/data/notification_channels.dart';
import 'package:budgetwise/features/notifications/data/notification_payload.dart';
import 'package:budgetwise/features/notifications/data/notifications_service.dart';
import 'package:flutter/foundation.dart';
import 'package:timezone/timezone.dart' as tz;

/// iOS caps scheduled local notifications at 64 per app.
///
/// Scheduling more is silently trimmed by the OS (it keeps the 64
/// soonest-firing and drops the rest), so the scheduler never relies on
/// that behavior: on iOS it selects the [iosScheduledNotificationLimit]
/// most imminent notifications itself (see [selectScheduledWindow]) and
/// schedules only those. Documented in DECISIONS.md (Phase 4, Task 7).
const int iosScheduledNotificationLimit = 64;

/// The per-platform cap on scheduled notifications, or null when the
/// platform has no cap the app must enforce.
///
/// iOS enforces [iosScheduledNotificationLimit]; Android behavior is
/// unchanged (no documented per-app scheduled-notification limit, so no
/// cap is applied).
int? scheduledWindowLimitFor(TargetPlatform platform) =>
    platform == TargetPlatform.iOS ? iosScheduledNotificationLimit : null;

/// One future notification the scheduler wants pending.
///
/// Everything [NotificationsService.scheduleNotification] needs, plus the
/// [windowKey] the rolling-window selection sorts and tie-breaks by. The
/// [id] is assigned deterministically per scheduling pass (see
/// `NotificationIds`), so re-running a pass with unchanged state yields
/// identical ids — no duplicates, no churn.
@immutable
class ScheduledNotification {
  /// Creates a scheduled-notification spec.
  const new({
    required this.windowKey,
    required this.fireAt,
    required this.id,
    required this.title,
    required this.body,
    required this.payload,
    required this.channel,
  });

  /// Stable identity across reschedule passes, e.g. `'bill:<ruleId>'` or
  /// `'digest'`. Unique within one pass; used as the sort tie-breaker so
  /// the selection is fully deterministic.
  final String windowKey;

  /// When the notification should fire (tz-aware wall clock, already
  /// quiet-hours-shifted).
  final tz.TZDateTime fireAt;

  /// The plugin notification id (per-pass deterministic).
  final int id;

  /// The notification title.
  final String title;

  /// The notification body.
  final String body;

  /// The tap payload.
  final NotificationPayload payload;

  /// The channel the notification is scheduled on.
  final NotificationChannelId channel;
}

/// Selects the notifications that stay scheduled.
///
/// Sorts [specs] by fire time ascending (ties broken by
/// [ScheduledNotification.windowKey], so the result is deterministic for
/// identical inputs) and keeps the first [limit] entries. A null
/// [limit] keeps everything — used on platforms
/// without a scheduled-notification cap.
///
/// Pure: no clock, no platform, no I/O. The input list is not mutated.
List<ScheduledNotification> selectScheduledWindow(
  List<ScheduledNotification> specs, {
  int? limit,
}) {
  final sorted = specs.toList()
    ..sort((a, b) {
      final byTime = a.fireAt.compareTo(b.fireAt);
      return byTime != 0 ? byTime : a.windowKey.compareTo(b.windowKey);
    });
  if (limit == null || sorted.length <= limit) {
    return sorted;
  }
  return sorted.sublist(0, limit);
}
