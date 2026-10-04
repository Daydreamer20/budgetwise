import 'dart:async';

import 'package:budgetwise/features/backup/data/auto_backup_engine.dart';
import 'package:budgetwise/features/backup/data/auto_backup_providers.dart';
import 'package:budgetwise/features/backup/data/backup_providers.dart';
import 'package:budgetwise/features/backup/data/backup_settings.dart';
import 'package:budgetwise/features/notifications/data/notification_providers.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

/// Automatic-backup settings sheet (replaces the Phase 6 Task 3
/// "coming soon" placeholder).
///
/// Weekly schedule (weekday + time), backup folder, keep-last-N, the
/// last/next run display, and a "back up now" shortcut — all through
/// Riverpod providers, no direct settings access from widgets beyond
/// the typed [BackupSettings] service.
class AutoBackupSheet extends ConsumerStatefulWidget {
  /// Creates the sheet.
  const new({super.key});

  @override
  ConsumerState<AutoBackupSheet> createState() => _AutoBackupSheetState();
}

class _AutoBackupSheetState extends ConsumerState<AutoBackupSheet> {
  bool _running = false;

  /// Localized weekday name; 2026-09-28 is a Monday, so day 1 lands on
  /// Monday … day 7 on Sunday.
  static String _weekdayName(BuildContext context, int dayOfWeek) {
    final locale = Localizations.localeOf(context).toString();
    return DateFormat.E(locale).format(DateTime(2026, 9, 27 + dayOfWeek));
  }

  static String _formatRun(BuildContext context, DateTime runAt) {
    final locale = Localizations.localeOf(context).toString();
    return DateFormat.yMMMd(locale).add_jm().format(runAt.toLocal());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final enabled = ref.watch(autoBackupEnabledProvider).value ?? false;
    final lastError = ref.watch(autoBackupLastErrorProvider).value;
    final notificationsOn =
        ref.watch(notificationsEnabledProvider).value ?? false;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.backupAutoTitle,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              key: const Key('autoBackupToggle'),
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.autoBackupEnabled),
              subtitle: Text(l10n.autoBackupEnabledSubtitle),
              value: enabled,
              onChanged: _running ? null : _setEnabled,
            ),
            Text(
              l10n.autoBackupUnencryptedNote,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (enabled) ...[
              const SizedBox(height: 8),
              const Divider(),
              _DayPicker(onChanged: _setDay),
              _TimeRow(onChanged: _setTimeMinutes),
              _FolderRow(onPick: _pickFolder),
              _KeepCountStepper(onChanged: _setKeepCount),
              const Divider(),
              const _RunHistoryRows(),
              const SizedBox(height: 8),
              _RunNowButton(running: _running, onPressed: _runNow),
            ],
            if (lastError != null) ...[
              const SizedBox(height: 16),
              _ErrorCard(error: lastError, onChooseFolder: _pickFolder),
            ],
            if (enabled && !notificationsOn) ...[
              const SizedBox(height: 16),
              const _NotificationsHint(),
            ],
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                key: const Key('autoBackupCloseButton'),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.backupCancel),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _setEnabled(bool value) async {
    final settings = ref.read(backupSettingsProvider);
    await settings.setAutoBackupEnabled(enabled: value);
    // Refresh the trigger immediately; the triggers provider also
    // re-derives it (debounced) as a safety net.
    await ref.read(autoBackupEngineProvider).rescheduleTrigger();
  }

  Future<void> _setDay(int dayOfWeek) async {
    await ref.read(backupSettingsProvider).setAutoBackupDayOfWeek(dayOfWeek);
    await ref.read(autoBackupEngineProvider).rescheduleTrigger();
  }

  Future<void> _setTimeMinutes(int minutes) async {
    await ref.read(backupSettingsProvider).setAutoBackupTimeMinutes(minutes);
    await ref.read(autoBackupEngineProvider).rescheduleTrigger();
  }

  Future<void> _pickFolder() async {
    final path = await ref.read(autoBackupFolderPickerProvider).pickDirectory();
    if (path == null || !mounted) return;
    final settings = ref.read(backupSettingsProvider);
    await settings.setAutoBackupDirectory(path);
    // A new folder resolves the previous folder error, if any.
    await settings.setAutoBackupLastError(null);
  }

  Future<void> _setKeepCount(int count) async {
    final clamped = count.clamp(
      BackupSettings.minKeepCount,
      BackupSettings.maxKeepCount,
    );
    await ref.read(backupSettingsProvider).setAutoBackupKeepCount(clamped);
    // Pruning itself happens via autoBackupTriggersProvider.
  }

  Future<void> _runNow() async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _running = true);
    try {
      final result = await ref.read(autoBackupEngineProvider).runBackupNow();
      if (!mounted) return;
      if (result.status == AutoBackupRunStatus.ran) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.autoBackupDone)));
      } else if (result.status == AutoBackupRunStatus.failed) {
        messenger.showSnackBar(
          SnackBar(
            // The run result's `detail` carries raw filesystem text for
            // logs; the user only ever sees the localized code message.
            content: Text(autoBackupErrorMessage(l10n, result.error)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }
}

/// Weekday picker: seven localized chips, Monday-first.
class _DayPicker extends ConsumerWidget {
  /// Creates the picker.
  const new({required this.onChanged});

  /// Called with the newly selected weekday (1 = Monday … 7 = Sunday).
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final selected =
        ref.watch(autoBackupDayOfWeekProvider).value ??
        BackupSettings.defaultDayOfWeek;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.autoBackupDay, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (var day = DateTime.monday; day <= DateTime.sunday; day++)
              ChoiceChip(
                key: Key('autoBackupDay-$day'),
                label: Text(_AutoBackupSheetState._weekdayName(context, day)),
                selected: selected == day,
                onSelected: (_) => onChanged(day),
              ),
          ],
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// Time-of-day row opening the platform time picker.
class _TimeRow extends ConsumerWidget {
  /// Creates the row.
  const new({required this.onChanged});

  /// Called with the new time, minutes since local midnight.
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final minutes =
        ref.watch(autoBackupTimeMinutesProvider).value ??
        BackupSettings.defaultTimeMinutes;
    final time = TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);
    return ListTile(
      key: const Key('autoBackupTimeTile'),
      contentPadding: EdgeInsets.zero,
      title: Text(l10n.autoBackupTime),
      trailing: Text(
        time.format(context),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      onTap: () async {
        final picked = await showTimePicker(
          context: context,
          initialTime: time,
        );
        if (picked != null) {
          onChanged(picked.hour * 60 + picked.minute);
        }
      },
    );
  }
}

/// Backup-folder row: current folder (or the default label) + change.
class _FolderRow extends ConsumerWidget {
  /// Creates the row.
  const new({required this.onPick});

  /// Opens the folder picker.
  final Future<void> Function() onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final directory = ref.watch(autoBackupDirectoryProvider).value;
    return ListTile(
      key: const Key('autoBackupFolderTile'),
      contentPadding: EdgeInsets.zero,
      title: Text(l10n.autoBackupFolder),
      subtitle: Text(
        directory ?? l10n.autoBackupFolderDefault,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: TextButton(
        key: const Key('autoBackupFolderChangeButton'),
        onPressed: () => unawaited(onPick()),
        child: Text(l10n.autoBackupFolderChange),
      ),
    );
  }
}

/// Keep-last-N stepper, clamped to [BackupSettings.minKeepCount] …
/// [BackupSettings.maxKeepCount].
class _KeepCountStepper extends ConsumerWidget {
  /// Creates the stepper.
  const new({required this.onChanged});

  /// Called with the new keep count.
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final count =
        ref.watch(autoBackupKeepCountProvider).value ??
        BackupSettings.defaultKeepCount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.autoBackupKeepCount,
          style: Theme.of(context).textTheme.titleSmall,
        ),
        Row(
          children: [
            IconButton(
              key: const Key('autoBackupKeepDecrease'),
              icon: const Icon(Icons.remove),
              tooltip: l10n.autoBackupKeepCount,
              onPressed: count > BackupSettings.minKeepCount
                  ? () => onChanged(count - 1)
                  : null,
            ),
            SizedBox(
              width: 40,
              child: Center(
                child: Text(
                  count.toString(),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ),
            IconButton(
              key: const Key('autoBackupKeepIncrease'),
              icon: const Icon(Icons.add),
              tooltip: l10n.autoBackupKeepCount,
              onPressed: count < BackupSettings.maxKeepCount
                  ? () => onChanged(count + 1)
                  : null,
            ),
          ],
        ),
        Text(
          l10n.autoBackupKeepCountHint,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// Last-run / next-run display.
class _RunHistoryRows extends ConsumerWidget {
  /// Creates the rows.
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final lastRun = ref.watch(autoBackupLastRunProvider).value;
    final nextRun = ref.watch(autoBackupNextRunProvider).value;
    final style = Theme.of(context).textTheme.bodyMedium;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(l10n.autoBackupLastBackup, style: style),
            Text(
              lastRun == null
                  ? l10n.autoBackupNever
                  : _AutoBackupSheetState._formatRun(context, lastRun),
              style: style,
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(l10n.autoBackupNextBackup, style: style),
            Text(
              nextRun == null
                  ? l10n.autoBackupNever
                  : _AutoBackupSheetState._formatRun(context, nextRun),
              style: style,
            ),
          ],
        ),
      ],
    );
  }
}

/// "Back up now" button with progress state.
class _RunNowButton extends StatelessWidget {
  /// Creates the button.
  const new({required this.running, required this.onPressed});

  /// Whether a backup is currently running.
  final bool running;

  /// Starts the backup.
  final Future<void> Function() onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (running) {
      return Row(
        key: const Key('autoBackupRunningIndicator'),
        children: [
          const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 12),
          Text(l10n.autoBackupRunning),
        ],
      );
    }
    return FilledButton.icon(
      key: const Key('autoBackupRunNowButton'),
      onPressed: () => unawaited(onPressed()),
      icon: const Icon(Icons.backup_outlined),
      label: Text(l10n.autoBackupRunNow),
    );
  }
}

/// Error card shown after a failed automatic backup.
class _ErrorCard extends StatelessWidget {
  /// Creates the card.
  const new({required this.error, required this.onChooseFolder});

  /// The failure code (see [AutoBackupErrorCodes]).
  final String error;

  /// Opens the folder picker to resolve the error.
  final Future<void> Function() onChooseFolder;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // Raw codes never reach the user unlocalized; unknown codes (none
    // exist today — defensive) get the generic message, never the code.
    final message = autoBackupErrorMessage(l10n, error);
    return Card(
      key: const Key('autoBackupErrorCard'),
      color: Theme.of(context).colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.error_outline,
                  color: Theme.of(context).colorScheme.onErrorContainer,
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(message)),
              ],
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                key: const Key('autoBackupErrorChooseFolderButton'),
                onPressed: () => unawaited(onChooseFolder()),
                child: Text(l10n.autoBackupFolderChange),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Hint shown when automatic backups are on but notifications are off:
/// the weekly reminder cannot fire, though the engine's due-check still
/// runs on app start.
class _NotificationsHint extends ConsumerWidget {
  /// Creates the hint.
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return Row(
      children: [
        Icon(
          Icons.notifications_off_outlined,
          size: 20,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            l10n.autoBackupReminderNeedsNotifications,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}

/// Localized, user-meaningful message for an automatic-backup failure.
///
/// Maps the [AutoBackupErrorCodes] code to its own string. Raw
/// filesystem details (kept on the run result's `detail` for logs) and
/// unknown codes never reach the user — the fallback is the generic
/// message, never the code itself.
String autoBackupErrorMessage(AppLocalizations l10n, String? code) {
  return switch (code) {
    AutoBackupErrorCodes.folderUnwritable =>
      l10n.autoBackupErrorFolderUnwritable,
    AutoBackupErrorCodes.backupFailed => l10n.autoBackupErrorBackupFailed,
    _ => l10n.autoBackupErrorUnknown,
  };
}
