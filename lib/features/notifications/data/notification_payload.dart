import 'dart:convert';

import 'package:meta/meta.dart';

/// Typed payload carried by every scheduled notification.
///
/// The plugin only transports an opaque string, so every notification the
/// app schedules encodes a [NotificationPayload] as JSON via [encode] and
/// the tap handler restores it with [decode]. The contract:
///
/// ```json
/// {"type": "billReminder", "id": "<rule-or-entity id>"}
/// ```
///
/// `type` is one of the [NotificationPayloadType] values and `id` is the
/// domain id of the entity the notification is about (recurring rule id,
/// budget id, …). Task 4's schedulers must always set both fields; the tap
/// handler must treat a missing/unparseable payload as "open the dashboard".
@immutable
class NotificationPayload {
  /// Creates a payload.
  const new({required this.type, required this.id});

  /// The notification kind; one of [NotificationPayloadType] values.
  final String type;

  /// The domain id of the entity this notification is about.
  final String id;

  /// Encodes this payload to the string stored on the notification.
  String encode() => jsonEncode(<String, String>{'type': type, 'id': id});

  /// Restores a payload from [encoded].
  ///
  /// Returns `null` when [encoded] is null or not a valid payload —
  /// the tap handler must fall back to the dashboard in that case.
  static NotificationPayload? decode(String? encoded) {
    if (encoded == null) {
      return null;
    }
    try {
      final decoded = jsonDecode(encoded);
      if (decoded is Map<String, Object?>) {
        final type = decoded['type'];
        final id = decoded['id'];
        if (type is String && id is String) {
          return NotificationPayload(type: type, id: id);
        }
      }
    } on FormatException {
      // Fall through to null below.
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NotificationPayload && type == other.type && id == other.id;

  @override
  int get hashCode => Object.hash(type, id);

  @override
  String toString() => 'NotificationPayload(type: $type, id: $id)';
}

/// The `NotificationPayload.type` values, one per notification kind.
///
/// Kept in sync with `NotificationChannelId`: the payload type and the
/// Android channel of a notification always agree.
class NotificationPayloadType {
  new _();

  /// A bill is due soon (recurring rule id in [NotificationPayload.id]).
  static const String billReminder = 'billReminder';

  /// A budget crossed an alert threshold (the budget id goes in the
  /// payload's `id` field).
  static const String budgetAlert = 'budgetAlert';

  /// The daily/weekly digest (no entity; [NotificationPayload.id] is empty).
  static const String digest = 'digest';

  /// A recurring rule posted automatically (the rule id goes in the
  /// payload's `id` field).
  static const String recurringPosted = 'recurringPosted';

  /// A savings goal crossed a milestone (the goal id goes in the
  /// payload's `id` field).
  static const String goalMilestone = 'goalMilestone';

  /// An automatic backup is due (Phase 6, Task 4; no entity, so
  /// [NotificationPayload.id] is empty — the tap opens the backup
  /// settings screen).
  static const String autoBackup = 'autoBackup';
}
