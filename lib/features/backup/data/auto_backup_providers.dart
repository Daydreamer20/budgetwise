import 'dart:async';

import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/backup/data/auto_backup_engine.dart';
import 'package:budgetwise/features/backup/data/backup_providers.dart';
import 'package:budgetwise/features/backup/data/backup_settings.dart';
import 'package:budgetwise/features/demo/data/demo_mode_state.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The automatic-backup engine; plain provider so tests can override.
final autoBackupEngineProvider = Provider<AutoBackupEngine>((ref) {
  return AutoBackupEngine(ref);
});

/// Picks the automatic-backup folder. A seam so widget tests can inject
/// a fake; production uses the platform directory picker.
abstract class AutoBackupFolderPicker {
  /// Opens the platform directory picker; null when the user cancels.
  Future<String?> pickDirectory();
}

/// [AutoBackupFolderPicker] backed by file_picker.
///
/// The returned path is written with `dart:io` directly. On Android the
/// Storage Access Framework grants the picker result; inside the app
/// sandbox no permission is needed at all.
class FilePickerAutoBackupFolderPicker implements AutoBackupFolderPicker {
  /// Creates the picker.
  const new();

  @override
  Future<String?> pickDirectory() => FilePicker.getDirectoryPath();
}

/// The active [AutoBackupFolderPicker]; overridden with a fake in tests.
final autoBackupFolderPickerProvider = Provider<AutoBackupFolderPicker>((ref) {
  return const FilePickerAutoBackupFolderPicker();
});

/// Arms the automatic-backup keep-count trigger.
///
/// When the user lowers the keep count, old automatic backups are pruned
/// immediately instead of waiting for the next run. Scheduling itself is
/// re-derived by the notification triggers provider, which watches the
/// backup schedule keys (see `_rescheduleSettingKeys`).
///
/// Implementation note: subscribes to the raw drift stream, not a
/// [StreamProvider] — see `notificationTriggersProvider` for why.
final Provider<void> autoBackupTriggersProvider = Provider<void>((ref) {
  // Demo mode is a sandbox: the demo database is never auto-backed up.
  if (ref.watch(demoModeActiveProvider)) {
    return;
  }
  final engine = ref.watch(autoBackupEngineProvider);
  final db = ref.watch(appDatabaseProvider);
  String? lastValue;
  final subscription = db.settingsDao
      .watchValue(BackupSettingKeys.autoBackupKeepCount)
      .listen((value) {
        if (lastValue != null && lastValue != value) {
          unawaited(
            engine.pruneOldBackups().then(
              (_) {},
              onError: (Object e) => debugPrint('Auto-backup prune failed: $e'),
            ),
          );
        }
        lastValue = value;
      });
  ref.onDispose(() => unawaited(subscription.cancel()));
});

/// Whether automatic backups are enabled.
final StreamProvider<bool> autoBackupEnabledProvider = StreamProvider<bool>((
  ref,
) {
  return ref.watch(backupSettingsProvider).watchAutoBackupEnabled();
});

/// The automatic-backup weekday, 1 = Monday … 7 = Sunday.
final StreamProvider<int> autoBackupDayOfWeekProvider = StreamProvider<int>((
  ref,
) {
  return ref.watch(backupSettingsProvider).watchAutoBackupDayOfWeek();
});

/// The automatic-backup time, minutes since local midnight.
final StreamProvider<int> autoBackupTimeMinutesProvider = StreamProvider<int>((
  ref,
) {
  return ref.watch(backupSettingsProvider).watchAutoBackupTimeMinutes();
});

/// How many automatic backups to keep.
final StreamProvider<int> autoBackupKeepCountProvider = StreamProvider<int>((
  ref,
) {
  return ref.watch(backupSettingsProvider).watchAutoBackupKeepCount();
});

/// The user-chosen backup folder path, or null for the default folder.
final StreamProvider<String?> autoBackupDirectoryProvider =
    StreamProvider<String?>((ref) {
      return ref.watch(backupSettingsProvider).watchAutoBackupDirectory();
    });

/// When the last automatic backup ran (UTC), or null when never.
final StreamProvider<DateTime?> autoBackupLastRunProvider =
    StreamProvider<DateTime?>((ref) {
      return ref.watch(backupSettingsProvider).watchAutoBackupLastRun();
    });

/// When the next automatic backup is due (UTC), or null when unknown.
final StreamProvider<DateTime?> autoBackupNextRunProvider =
    StreamProvider<DateTime?>((ref) {
      return ref.watch(backupSettingsProvider).watchAutoBackupNextRun();
    });

/// The last automatic-backup failure code, or null when healthy.
final StreamProvider<String?> autoBackupLastErrorProvider =
    StreamProvider<String?>((ref) {
      return ref.watch(backupSettingsProvider).watchAutoBackupLastError();
    });
