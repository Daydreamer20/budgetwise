import 'dart:async';

import 'package:budgetwise/features/notifications/data/notification_channels.dart';
import 'package:budgetwise/features/notifications/data/notification_providers.dart';
import 'package:budgetwise/features/notifications/data/notification_settings.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Notification preferences: master switch, per-type toggles, quiet
/// hours, bill-reminder lead time, and the digest cadence. All state flows
/// through Riverpod providers backed by the Settings table; no direct
/// database access.
class NotificationsSettingsScreen extends ConsumerWidget {
  /// Creates the notifications settings screen.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final masterEnabled =
        ref.watch(notificationsEnabledProvider).value ?? false;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.notifTitle)),
      body: ListView(
        children: [
          _MasterSwitch(enabled: masterEnabled),
          const Divider(),
          _SectionHeader(title: l10n.notifTypesSection),
          for (final channel in NotificationChannelId.values)
            _TypeSwitch(channel: channel, masterEnabled: masterEnabled),
          const Divider(),
          _SectionHeader(title: l10n.notifQuietHoursSection),
          _QuietHoursSection(masterEnabled: masterEnabled),
          const Divider(),
          _SectionHeader(title: l10n.notifBillReminderSection),
          _BillReminderSection(masterEnabled: masterEnabled),
          const Divider(),
          _SectionHeader(title: l10n.notifDigestSection),
          _DigestFrequencyRow(masterEnabled: masterEnabled),
          _DigestTimeRow(masterEnabled: masterEnabled),
        ],
      ),
    );
  }
}

/// Localized channel texts for channel creation, built from [l10n].
NotificationChannelTexts _channelTexts(AppLocalizations l10n) {
  return NotificationChannelTexts(
    billRemindersName: l10n.notifChannelBillReminders,
    billRemindersDescription: l10n.notifChannelBillRemindersDesc,
    budgetAlertsName: l10n.notifChannelBudgetAlerts,
    budgetAlertsDescription: l10n.notifChannelBudgetAlertsDesc,
    digestName: l10n.notifChannelDigest,
    digestDescription: l10n.notifChannelDigestDesc,
    recurringPostedName: l10n.notifChannelRecurringPosted,
    recurringPostedDescription: l10n.notifChannelRecurringPostedDesc,
    goalMilestonesName: l10n.notifChannelGoalMilestones,
    goalMilestonesDescription: l10n.notifChannelGoalMilestonesDesc,
    autoBackupName: l10n.notifChannelAutoBackup,
    autoBackupDescription: l10n.notifChannelAutoBackupDesc,
  );
}

/// Master switch: enabling runs the OS permission flow first.
class _MasterSwitch extends ConsumerWidget {
  const new({required this.enabled});

  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return SwitchListTile(
      key: const Key('notifMasterSwitch'),
      title: Text(l10n.notifMaster),
      subtitle: Text(l10n.notifMasterSubtitle),
      value: enabled,
      onChanged: (value) => _onChanged(context, ref, value),
    );
  }

  Future<void> _onChanged(
    BuildContext context,
    WidgetRef ref,
    bool value,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final settings = ref.read(notificationSettingsProvider);
    final service = ref.read(notificationsServiceProvider);
    if (!value) {
      await settings.setEnabled(enabled: false);
      return;
    }
    final status = await service.requestPermissions();
    await settings.setEnabled(enabled: status.notificationsGranted);
    if (!context.mounted) {
      return;
    }
    if (status.notificationsGranted) {
      // Permission granted: create the localized Android channels now so
      // the OS settings show the right names before anything schedules.
      await service.init(channelTexts: _channelTexts(l10n));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.notifPermissionDenied),
          action: SnackBarAction(
            label: l10n.notifOpenSettings,
            onPressed: service.openAppNotificationSettings,
          ),
        ),
      );
    }
  }
}

/// Section header row.
class _SectionHeader extends StatelessWidget {
  const new({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Text(title, style: Theme.of(context).textTheme.titleSmall),
    );
  }
}

/// Per-type toggle for one [NotificationChannelId].
class _TypeSwitch extends ConsumerWidget {
  const new({required this.channel, required this.masterEnabled});

  final NotificationChannelId channel;
  final bool masterEnabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final enabled =
        ref.watch(notificationTypeEnabledProvider(channel)).value ?? true;
    return SwitchListTile(
      key: Key('notifTypeSwitch-${channel.name}'),
      title: Text(_title(l10n)),
      subtitle: Text(_subtitle(l10n)),
      value: enabled,
      onChanged: masterEnabled
          ? (value) => ref
                .read(notificationSettingsProvider)
                .setTypeEnabled(channel, enabled: value)
          : null,
    );
  }

  String _title(AppLocalizations l10n) => switch (channel) {
    NotificationChannelId.billReminders => l10n.notifBillReminders,
    NotificationChannelId.budgetAlerts => l10n.notifBudgetAlerts,
    NotificationChannelId.digest => l10n.notifDigest,
    NotificationChannelId.recurringPosted => l10n.notifRecurringPosted,
    NotificationChannelId.goalMilestones => l10n.notifGoalMilestones,
    NotificationChannelId.autoBackup => l10n.notifAutoBackup,
  };

  String _subtitle(AppLocalizations l10n) => switch (channel) {
    NotificationChannelId.billReminders => l10n.notifBillRemindersSubtitle,
    NotificationChannelId.budgetAlerts => l10n.notifBudgetAlertsSubtitle,
    NotificationChannelId.digest => l10n.notifDigestSubtitle,
    NotificationChannelId.recurringPosted => l10n.notifRecurringPostedSubtitle,
    NotificationChannelId.goalMilestones => l10n.notifGoalMilestonesSubtitle,
    NotificationChannelId.autoBackup => l10n.notifAutoBackupSubtitle,
  };
}

/// Quiet-hours switch plus start/end time pickers.
class _QuietHoursSection extends ConsumerWidget {
  const new({required this.masterEnabled});

  final bool masterEnabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final enabled = ref.watch(quietHoursEnabledProvider).value ?? false;
    final start = ref.watch(quietHoursStartProvider).value ?? 22 * 60;
    final end = ref.watch(quietHoursEndProvider).value ?? 7 * 60;
    final interactive = masterEnabled && enabled;
    return Column(
      children: [
        SwitchListTile(
          key: const Key('notifQuietHoursSwitch'),
          title: Text(l10n.notifQuietHours),
          subtitle: Text(l10n.notifQuietHoursSubtitle),
          value: enabled,
          onChanged: masterEnabled
              ? (value) => ref
                    .read(notificationSettingsProvider)
                    .setQuietHoursEnabled(enabled: value)
              : null,
        ),
        ListTile(
          key: const Key('notifQuietHoursStart'),
          title: Text(l10n.notifQuietHoursStart),
          trailing: Text(_formatTime(context, start)),
          enabled: interactive,
          onTap: interactive
              ? () => _pickTime(context, ref, start, end, isStart: true)
              : null,
        ),
        ListTile(
          key: const Key('notifQuietHoursEnd'),
          title: Text(l10n.notifQuietHoursEnd),
          trailing: Text(_formatTime(context, end)),
          enabled: interactive,
          onTap: interactive
              ? () => _pickTime(context, ref, start, end, isStart: false)
              : null,
        ),
      ],
    );
  }

  Future<void> _pickTime(
    BuildContext context,
    WidgetRef ref,
    int start,
    int end, {
    required bool isStart,
  }) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _toTimeOfDay(isStart ? start : end),
    );
    if (picked == null || !context.mounted) {
      return;
    }
    final minutes = picked.hour * 60 + picked.minute;
    await ref
        .read(notificationSettingsProvider)
        .setQuietHours(
          startMinutes: isStart ? minutes : start,
          endMinutes: isStart ? end : minutes,
        );
  }
}

/// Bill-reminder lead time: how many days before a bill's due date the
/// reminder fires, plus the reminder time of day.
class _BillReminderSection extends ConsumerWidget {
  const new({required this.masterEnabled});

  final bool masterEnabled;

  /// Lead-time choices offered in the dropdown (0 = same day).
  static const List<int> leadTimeOptions = <int>[0, 1, 2, 3, 5, 7];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final daysBefore = ref.watch(billReminderDaysBeforeProvider).value ?? 1;
    final time = ref.watch(billReminderTimeProvider).value ?? 9 * 60;
    return Column(
      children: [
        ListTile(
          key: const Key('notifBillReminderDaysBefore'),
          title: Text(l10n.notifBillReminderDaysTitle),
          enabled: masterEnabled,
          trailing: DropdownButton<int>(
            value: leadTimeOptions.contains(daysBefore)
                ? daysBefore
                : leadTimeOptions[1],
            onChanged: masterEnabled
                ? (days) {
                    if (days != null) {
                      unawaited(
                        ref
                            .read(notificationSettingsProvider)
                            .setBillReminderDaysBefore(days),
                      );
                    }
                  }
                : null,
            items: [
              for (final option in leadTimeOptions)
                DropdownMenuItem(
                  value: option,
                  child: Text(l10n.notifBillReminderDays(option)),
                ),
            ],
          ),
        ),
        ListTile(
          key: const Key('notifBillReminderTime'),
          title: Text(l10n.notifBillReminderTime),
          trailing: Text(_formatTime(context, time)),
          enabled: masterEnabled,
          onTap: masterEnabled
              ? () async {
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: _toTimeOfDay(time),
                  );
                  if (picked == null || !context.mounted) {
                    return;
                  }
                  await ref
                      .read(notificationSettingsProvider)
                      .setBillReminderTime(picked.hour * 60 + picked.minute);
                }
              : null,
        ),
      ],
    );
  }
}

/// Digest cadence row: daily or weekly, segmented buttons.
class _DigestFrequencyRow extends ConsumerWidget {
  const new({required this.masterEnabled});

  final bool masterEnabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final frequency =
        ref.watch(digestFrequencyProvider).value ?? DigestFrequency.daily;
    return ListTile(
      title: Text(l10n.notifDigestFrequency),
      enabled: masterEnabled,
      trailing: SegmentedButton<DigestFrequency>(
        segments: [
          ButtonSegment(
            value: DigestFrequency.daily,
            label: Text(l10n.notifDigestDaily),
          ),
          ButtonSegment(
            value: DigestFrequency.weekly,
            label: Text(l10n.notifDigestWeekly),
          ),
        ],
        selected: {frequency},
        onSelectionChanged: masterEnabled
            ? (selection) => unawaited(
                ref
                    .read(notificationSettingsProvider)
                    .setDigestFrequency(selection.first),
              )
            : null,
      ),
    );
  }
}

/// Digest time picker row.
class _DigestTimeRow extends ConsumerWidget {
  const new({required this.masterEnabled});

  final bool masterEnabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final digestTime = ref.watch(digestTimeProvider).value ?? 8 * 60;
    return ListTile(
      key: const Key('notifDigestTime'),
      title: Text(l10n.notifDigestTime),
      trailing: Text(_formatTime(context, digestTime)),
      enabled: masterEnabled,
      onTap: masterEnabled
          ? () async {
              final picked = await showTimePicker(
                context: context,
                initialTime: _toTimeOfDay(digestTime),
              );
              if (picked == null || !context.mounted) {
                return;
              }
              await ref
                  .read(notificationSettingsProvider)
                  .setDigestTime(picked.hour * 60 + picked.minute);
            }
          : null,
    );
  }
}

TimeOfDay _toTimeOfDay(int minutes) =>
    TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);

String _formatTime(BuildContext context, int minutes) =>
    MaterialLocalizations.of(context).formatTimeOfDay(_toTimeOfDay(minutes));
