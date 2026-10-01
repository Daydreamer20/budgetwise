import 'package:budgetwise/features/notifications/data/notification_payload.dart';

/// Maps a tapped notification's payload to the app route it should open.
///
/// The tap handler (registered via `NotificationsService.init`'s
/// `onNotificationTap`) decodes the tapped notification's payload and
/// navigates here. The mapping is pure so it is unit-testable without
/// the plugin.
///
/// Fallback contract (see [NotificationPayload.decode]): a missing,
/// unparseable, or unknown-typed payload opens the dashboard (`/`).
String routeForPayload(NotificationPayload? payload) {
  if (payload == null) {
    return '/';
  }
  switch (payload.type) {
    case NotificationPayloadType.billReminder:
      // There is no per-rule bill screen: the reminder is about one of
      // the rules listed on the upcoming-bills screen.
      return '/bills';
    case NotificationPayloadType.budgetAlert:
      return '/budgets/${payload.id}';
    case NotificationPayloadType.digest:
      return '/';
    case NotificationPayloadType.recurringPosted:
      return _recurringPostedRoute(payload.id);
    case NotificationPayloadType.goalMilestone:
      return '/goals/${payload.id}';
    case NotificationPayloadType.autoBackup:
      // The backup ran (or will run) from the engine's due-check; the
      // tap opens the backup settings so the user can see the result.
      return '/settings/backup';
    default:
      return '/';
  }
}

/// Where a `recurringPosted` tap lands depends on which notification it
/// was.
///
/// The auto-post batch notice and the ask-first summary share the
/// `recurringPosted` payload type but carry different ids: the batch
/// notice carries the posting date (`yyyy-MM-dd`), while the summary
/// carries the oldest pending rule's id (see
/// `NotificationScheduler.syncAskFirstSummary`). The batch notice opens
/// the transactions list, where the posted rows live; the summary opens
/// the upcoming-bills screen, which hosts the ask-first confirm UI.
String _recurringPostedRoute(String id) =>
    _batchDateId.hasMatch(id) ? '/transactions' : '/bills';

/// Matches the `yyyy-MM-dd` posting-date ids the batch notice carries.
///
/// Rule ids are UUIDs, so they can never match this shape.
final RegExp _batchDateId = RegExp(r'^\d{4}-\d{2}-\d{2}$');
