import 'package:meta/meta.dart';

/// The notification kinds BudgetWise schedules, one Android channel each.
///
/// The payload type (`NotificationPayloadType`) and the channel of a
/// notification always agree, so Task 8's tap handler can route on either.
enum NotificationChannelId {
  /// Bill-due reminders (Phase 4, Task 4). Time-sensitive: high importance.
  billReminders,

  /// Budget threshold alerts (Phase 4, Task 4). Time-sensitive: high.
  budgetAlerts,

  /// The daily/weekly digest (Phase 4, Task 4). Not urgent: default.
  digest,

  /// "Recurring transaction posted" notices (Phase 4, Task 4). Default.
  recurringPosted,

  /// Savings-goal milestone alerts (Phase 5, Task 2). Not urgent: default.
  goalMilestones,

  /// Automatic-backup reminders (Phase 6, Task 4). Not urgent: default.
  ///
  /// The notification is a reminder only — local notifications cannot
  /// execute code, so the backup itself runs from the engine's due-check
  /// on app start/resume (see `AutoBackupEngine`).
  autoBackup,
}

/// Extension with the stable channel ids and per-channel configuration.
extension NotificationChannelIdX on NotificationChannelId {
  /// The Android notification-channel id (stable; changing it orphans the
  /// user's per-channel OS settings).
  String get channelId => switch (this) {
    NotificationChannelId.billReminders => 'budgetwise_bill_reminders',
    NotificationChannelId.budgetAlerts => 'budgetwise_budget_alerts',
    NotificationChannelId.digest => 'budgetwise_digest',
    NotificationChannelId.recurringPosted => 'budgetwise_recurring_posted',
    NotificationChannelId.goalMilestones => 'budgetwise_goal_milestones',
    NotificationChannelId.autoBackup => 'budgetwise_auto_backup',
  };

  /// The payload `type` string for notifications on this channel.
  String get payloadType => switch (this) {
    NotificationChannelId.billReminders => 'billReminder',
    NotificationChannelId.budgetAlerts => 'budgetAlert',
    NotificationChannelId.digest => 'digest',
    NotificationChannelId.recurringPosted => 'recurringPosted',
    NotificationChannelId.goalMilestones => 'goalMilestone',
    NotificationChannelId.autoBackup => 'autoBackup',
  };

  /// Whether notifications on this channel are time-sensitive.
  bool get isTimeSensitive => switch (this) {
    NotificationChannelId.billReminders ||
    NotificationChannelId.budgetAlerts => true,
    NotificationChannelId.digest ||
    NotificationChannelId.recurringPosted ||
    NotificationChannelId.goalMilestones ||
    NotificationChannelId.autoBackup => false,
  };
}

/// Localized display names for the Android notification channels.
///
/// Channel names are shown in the OS notification settings, so they come
/// from ARB at creation time. The `fallback` factory is plain English data (the
/// same category as the category seed names) used only when a notification
/// is scheduled before the settings screen was ever opened.
@immutable
class NotificationChannelTexts {
  /// Localized names, e.g. from `AppLocalizations`.
  const new({
    required this.billRemindersName,
    required this.billRemindersDescription,
    required this.budgetAlertsName,
    required this.budgetAlertsDescription,
    required this.digestName,
    required this.digestDescription,
    required this.recurringPostedName,
    required this.recurringPostedDescription,
    required this.goalMilestonesName,
    required this.goalMilestonesDescription,
    required this.autoBackupName,
    required this.autoBackupDescription,
  });

  /// English fallback used when no localized texts were ever provided.
  const new fallback()
    : billRemindersName = 'Bill reminders',
      billRemindersDescription = 'Reminders for upcoming bills',
      budgetAlertsName = 'Budget alerts',
      budgetAlertsDescription = 'Alerts when a budget crosses a threshold',
      digestName = 'Digest',
      digestDescription = 'Daily or weekly spending summary',
      recurringPostedName = 'Recurring transactions',
      recurringPostedDescription =
          'Notices when a recurring transaction is posted',
      goalMilestonesName = 'Goal milestones',
      goalMilestonesDescription =
          'Alerts when a savings goal reaches a milestone',
      autoBackupName = 'Automatic backups',
      autoBackupDescription = 'Weekly automatic-backup reminders';

  /// Looks up the display name for [channel].
  String nameFor(NotificationChannelId channel) => switch (channel) {
    NotificationChannelId.billReminders => billRemindersName,
    NotificationChannelId.budgetAlerts => budgetAlertsName,
    NotificationChannelId.digest => digestName,
    NotificationChannelId.recurringPosted => recurringPostedName,
    NotificationChannelId.goalMilestones => goalMilestonesName,
    NotificationChannelId.autoBackup => autoBackupName,
  };

  /// Looks up the description for [channel].
  String descriptionFor(NotificationChannelId channel) => switch (channel) {
    NotificationChannelId.billReminders => billRemindersDescription,
    NotificationChannelId.budgetAlerts => budgetAlertsDescription,
    NotificationChannelId.digest => digestDescription,
    NotificationChannelId.recurringPosted => recurringPostedDescription,
    NotificationChannelId.goalMilestones => goalMilestonesDescription,
    NotificationChannelId.autoBackup => autoBackupDescription,
  };

  /// Display name for the bill-reminders channel.
  final String billRemindersName;

  /// Description for the bill-reminders channel.
  final String billRemindersDescription;

  /// Display name for the budget-alerts channel.
  final String budgetAlertsName;

  /// Description for the budget-alerts channel.
  final String budgetAlertsDescription;

  /// Display name for the digest channel.
  final String digestName;

  /// Description for the digest channel.
  final String digestDescription;

  /// Display name for the recurring-posted channel.
  final String recurringPostedName;

  /// Description for the recurring-posted channel.
  final String recurringPostedDescription;

  /// Display name for the goal-milestones channel.
  final String goalMilestonesName;

  /// Description for the goal-milestones channel.
  final String goalMilestonesDescription;

  /// Display name for the automatic-backups channel.
  final String autoBackupName;

  /// Description for the automatic-backups channel.
  final String autoBackupDescription;
}
