import 'dart:io';

import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/storage/app_directories.dart';
import 'package:budgetwise/features/backup/data/backup_providers.dart';
import 'package:budgetwise/features/backup/data/backup_settings.dart';
import 'package:budgetwise/features/backup/domain/auto_backup_schedule.dart'
    show autoBackupFilePrefix, autoBackupFilename, isAutoBackupDue;
import 'package:budgetwise/features/backup/domain/backup_format.dart';
import 'package:budgetwise/features/notifications/data/notification_scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

/// Failure codes stored under [BackupSettingKeys.autoBackupLastError].
class AutoBackupErrorCodes {
  new _();

  /// The backup folder could not be created or written to (revoked
  /// access, read-only location, …). The engine disables automatic
  /// backups when this happens; the settings UI explains and offers a
  /// new folder.
  static const String folderUnwritable = 'folderUnwritable';

  /// The backup creation itself failed (snapshot or write error that is
  /// not a folder problem). Unlike [folderUnwritable], this does not
  /// disable automatic backups.
  static const String backupFailed = 'backupFailed';
}

/// The outcome of an automatic-backup run attempt.
enum AutoBackupRunStatus {
  /// A backup was created, written, and pruned.
  ran,

  /// Skipped: automatic backups are disabled.
  skippedDisabled,

  /// Skipped: the next run is still in the future.
  skippedNotDue,

  /// The run failed; see [AutoBackupRunResult.error].
  failed,
}

/// The result of [AutoBackupEngine.runDueBackup] / `runBackupNow`.
class AutoBackupRunResult {
  /// Creates the result.
  const new({
    required this.status,
    this.fileName,
    this.prunedCount = 0,
    this.nextRun,
    this.error,
    this.detail,
  });

  /// What happened.
  final AutoBackupRunStatus status;

  /// The backup file name, when [status] is [AutoBackupRunStatus.ran].
  final String? fileName;

  /// How many old backups pruning deleted, when ran.
  final int prunedCount;

  /// The newly computed next run, when ran.
  final DateTime? nextRun;

  /// The failure code (see [AutoBackupErrorCodes]), when failed.
  final String? error;

  /// Human-readable failure detail, when failed.
  final String? detail;

  @override
  String toString() =>
      'AutoBackupRunResult(status: $status, fileName: $fileName, '
      'prunedCount: $prunedCount, error: $error)';
}

/// Runs automatic backups: due-check, creation, folder write, and
/// keep-last-N pruning.
///
/// The weekly *trigger* is a notification scheduled through the Phase 4
/// [NotificationScheduler] (see `scheduleAutoBackupTrigger`) — a
/// reminder, because local notifications cannot execute code. The actual
/// backup runs here: on app start/resume when the stored next-run has
/// passed (catch-up, at most one run — a missed week never backfills),
/// or immediately via `runBackupNow`.
///
/// Automatic backups are always unencrypted: there is nowhere to keep a
/// password for unattended use (see DECISIONS.md).
class AutoBackupEngine {
  /// Creates the engine on the given ref.
  new(this._ref);

  final Ref _ref;

  BackupSettings get _settings => _ref.read(backupSettingsProvider);

  /// Runs the backup when it is due, otherwise skips.
  ///
  /// Due means the stored next-run has passed. A missing next-run (never
  /// scheduled) computes and stores the first fire time instead of
  /// backfilling — enabling auto-backup never triggers an immediate
  /// backup; the "back up now" action is the explicit path.
  Future<AutoBackupRunResult> runDueBackup({DateTime? now}) async {
    if (!await _settings.isAutoBackupEnabled()) {
      return const AutoBackupRunResult(
        status: AutoBackupRunStatus.skippedDisabled,
      );
    }
    final effectiveNow = now ?? DateTime.now();
    final nextRun = await _settings.autoBackupNextRun();
    if (nextRun == null) {
      // First scheduling pass: derive the trigger (which stores the
      // next run) instead of backfilling a backup — enabling
      // auto-backup never triggers an immediate backup.
      await rescheduleTrigger(now: effectiveNow);
      return const AutoBackupRunResult(
        status: AutoBackupRunStatus.skippedNotDue,
      );
    }
    if (!isAutoBackupDue(now: effectiveNow, nextRun: nextRun)) {
      return const AutoBackupRunResult(
        status: AutoBackupRunStatus.skippedNotDue,
      );
    }
    return await _runBackup(effectiveNow);
  }

  /// Runs a backup immediately, regardless of the schedule.
  ///
  /// Still requires automatic backups to be enabled (the folder and
  /// keep-count are the auto-backup ones); rolls the next run forward
  /// from now.
  Future<AutoBackupRunResult> runBackupNow({DateTime? now}) async {
    if (!await _settings.isAutoBackupEnabled()) {
      return const AutoBackupRunResult(
        status: AutoBackupRunStatus.skippedDisabled,
      );
    }
    return await _runBackup(now ?? DateTime.now());
  }

  /// Refreshes the weekly trigger notification from current settings.
  ///
  /// Called after runs and settings changes; delegates to the
  /// notification scheduler, which also re-stores the next run.
  Future<void> rescheduleTrigger({DateTime? now}) async {
    await _ref
        .read(notificationSchedulerProvider)
        .scheduleAutoBackupTrigger(now: now);
  }

  Future<AutoBackupRunResult> _runBackup(DateTime now) async {
    final Directory dir;
    try {
      dir = await _resolveDirectory();
      await dir.create(recursive: true);
    } on FileSystemException catch (e) {
      return await _recordFailure(AutoBackupErrorCodes.folderUnwritable, '$e');
    }
    final filename = autoBackupFilename(now: now);
    final file = File(p.join(dir.path, filename));
    try {
      final paths = await _ref.read(backupPathsProvider.future);
      final db = _ref.read(appDatabaseProvider);
      final service = _ref.read(backupServiceProvider);
      // Unencrypted by design: no unattended password storage (DECISIONS.md).
      final bytes = await service.createBackup(
        db: db,
        attachmentsDir: paths.attachmentsDir,
        now: now,
      );
      await file.writeAsBytes(bytes, flush: true);
    } on FileSystemException catch (e) {
      await _deleteQuietly(file);
      return await _recordFailure(AutoBackupErrorCodes.folderUnwritable, '$e');
    } on BackupException catch (e) {
      // A snapshot failure is not a folder problem: report it without
      // disabling automatic backups.
      await _deleteQuietly(file);
      return AutoBackupRunResult(
        status: AutoBackupRunStatus.failed,
        error: AutoBackupErrorCodes.backupFailed,
        detail: e.toString(),
      );
    }
    final pruned = await pruneOldBackups(directory: dir);
    await _settings.setAutoBackupLastRun(now);
    await _settings.setAutoBackupLastError(null);
    // Refreshes the trigger and re-stores the next run (quiet-hours
    // shifted) — a single computation path for the next fire time.
    await rescheduleTrigger(now: now);
    final nextRun = await _settings.autoBackupNextRun();
    return AutoBackupRunResult(
      status: AutoBackupRunStatus.ran,
      fileName: filename,
      prunedCount: pruned,
      nextRun: nextRun,
    );
  }

  /// Deletes automatic backups beyond the keep count, oldest first.
  ///
  /// Only files with the [autoBackupFilePrefix] are considered — manual
  /// backups and anything else in the folder are never touched. Returns
  /// the number of files deleted.
  Future<int> pruneOldBackups({Directory? directory}) async {
    final dir = directory ?? await _resolveDirectory();
    if (!dir.existsSync()) {
      return 0;
    }
    final keep = await _settings.autoBackupKeepCount();
    final candidates =
        dir
            .listSync()
            .whereType<File>()
            .where((f) => p.basename(f.path).startsWith(autoBackupFilePrefix))
            .toList()
          // Names embed a sortable timestamp, so filename order is
          // newest-first.
          ..sort((a, b) => b.path.compareTo(a.path));
    var deleted = 0;
    for (final file in candidates.skip(keep)) {
      try {
        file.deleteSync();
        deleted++;
      } on FileSystemException {
        // Best effort: a locked file must not fail the backup run.
      }
    }
    return deleted;
  }

  /// The effective backup folder: the user-chosen one, or the default
  /// app-internal folder.
  Future<Directory> _resolveDirectory() async {
    final custom = await _settings.autoBackupDirectory();
    if (custom != null && custom.isNotEmpty) {
      return Directory(custom);
    }
    return await defaultAutoBackupDirectory();
  }

  /// Records a folder failure: persists the error code and disables
  /// automatic backups so the failure is visible and does not repeat
  /// silently.
  Future<AutoBackupRunResult> _recordFailure(String code, String detail) async {
    await _settings.setAutoBackupLastError(code);
    await _settings.setAutoBackupEnabled(enabled: false);
    return AutoBackupRunResult(
      status: AutoBackupRunStatus.failed,
      error: code,
      detail: detail,
    );
  }
}

Future<void> _deleteQuietly(File file) async {
  try {
    if (file.existsSync()) {
      file.deleteSync();
    }
  } on Object {
    // Best effort.
  }
}
