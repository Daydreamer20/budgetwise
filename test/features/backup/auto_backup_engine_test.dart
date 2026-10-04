import 'dart:io';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/backup/data/auto_backup_engine.dart';
import 'package:budgetwise/features/backup/data/auto_backup_providers.dart';
import 'package:budgetwise/features/backup/data/backup_providers.dart';
import 'package:budgetwise/features/backup/data/backup_settings.dart';
import 'package:budgetwise/features/notifications/data/notification_channels.dart';
import 'package:budgetwise/features/notifications/data/notification_payload.dart';
import 'package:budgetwise/features/notifications/data/notification_providers.dart';
import 'package:budgetwise/features/notifications/data/notification_scheduler.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart';
import 'package:timezone/timezone.dart' as tz;

import '../notifications/fake_notifications_service.dart';

/// File-backed engine tests: the engine shells out to `VACUUM INTO`,
/// which requires a real on-disk database, so an in-memory test DB
/// will not do.
void main() {
  late tz.Location manila;
  late Directory tmp;
  late Directory dbDir;
  late Directory backupDir;
  late Directory attachmentsDir;
  late AppDatabase db;
  late BackupSettings settings;
  late FakeNotificationsService fake;
  late ProviderContainer container;
  late AutoBackupEngine engine;

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    initializeTimeZones();
    manila = tz.getLocation('Asia/Manila');
  });

  setUp(() async {
    tz.setLocalLocation(manila);
    tmp = await Directory.systemTemp.createTemp('auto-backup-engine-test-');
    dbDir = Directory('${tmp.path}/db')..createSync(recursive: true);
    backupDir = Directory('${tmp.path}/backups')..createSync(recursive: true);
    attachmentsDir = Directory('${tmp.path}/attachments')
      ..createSync(recursive: true);
    db = AppDatabase(
      DatabaseConnection(
        NativeDatabase(File('${dbDir.path}/budgetwise.sqlite')),
      ),
    );
    settings = BackupSettings(db.settingsDao);
    fake = FakeNotificationsService();
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        backupPathsProvider.overrideWith(
          (ref) async => BackupPaths(
            dbFile: File('${dbDir.path}/budgetwise.sqlite'),
            attachmentsDir: attachmentsDir,
          ),
        ),
        notificationsServiceProvider.overrideWithValue(fake),
      ],
    );
    engine = container.read(autoBackupEngineProvider);
    // The engine must never touch path_provider in tests: always point
    // it at an explicit temp folder.
    await settings.setAutoBackupDirectory(backupDir.path);
  });

  tearDown(() async {
    container.dispose();
    await db.close();
    if (tmp.existsSync()) {
      tmp.deleteSync(recursive: true);
    }
  });

  Future<List<File>> autoBackupFiles() async => backupDir
      .listSync()
      .whereType<File>()
      .where((f) => f.path.contains('budgetwise-auto-backup-'))
      .toList();

  group('runDueBackup', () {
    test('does nothing while disabled', () async {
      await settings.setAutoBackupEnabled(enabled: false);
      final result = await engine.runDueBackup(now: DateTime(2026, 10, 2, 10));
      expect(result.status, AutoBackupRunStatus.skippedDisabled);
      expect(await autoBackupFiles(), isEmpty);
      expect(fake.scheduled, isEmpty);
      expect(await settings.autoBackupNextRun(), isNull);
    });

    test('first enable schedules the trigger without backfilling', () async {
      await settings.setAutoBackupEnabled(enabled: true);
      // Friday 2026-10-02 10:00 Manila wall clock.
      final result = await engine.runDueBackup(now: DateTime(2026, 10, 2, 10));
      expect(result.status, AutoBackupRunStatus.skippedNotDue);
      // No backup file: enabling never triggers an immediate backup.
      expect(await autoBackupFiles(), isEmpty);
      // The next run is stored: Sunday 2026-10-04 03:00 Manila.
      final nextRun = await settings.autoBackupNextRun();
      expect(nextRun, isNotNull);
      expect(
        nextRun!.isAtSameMomentAs(
          tz.TZDateTime(manila, 2026, 10, 4, 3).toUtc(),
        ),
        isTrue,
      );
      // The weekly trigger notification is scheduled.
      final triggers = fake.scheduled
          .where((s) => s.id == NotificationIds.autoBackup)
          .toList();
      expect(triggers, hasLength(1));
      expect(triggers.single.channel, NotificationChannelId.autoBackup);
      expect(triggers.single.payload.type, NotificationPayloadType.autoBackup);
    });

    test('does nothing before the next run', () async {
      await settings.setAutoBackupEnabled(enabled: true);
      await settings.setAutoBackupNextRun(DateTime.utc(2026, 10, 9, 3));
      final result = await engine.runDueBackup(now: DateTime(2026, 10, 2, 10));
      expect(result.status, AutoBackupRunStatus.skippedNotDue);
      expect(await autoBackupFiles(), isEmpty);
    });

    test(
      'due run writes an unencrypted backup and rolls the schedule',
      () async {
        await settings.setAutoBackupEnabled(enabled: true);
        await settings.setAutoBackupNextRun(DateTime.utc(2026, 10));
        final result = await engine.runDueBackup(
          now: DateTime(2026, 10, 2, 10),
        );
        expect(result.status, AutoBackupRunStatus.ran);
        expect(result.fileName, startsWith('budgetwise-auto-backup-'));
        expect(result.prunedCount, 0);
        expect(result.error, isNull);

        final file = File('${backupDir.path}/${result.fileName}');
        expect(file.existsSync(), isTrue);
        // Unencrypted by design: a plain ZIP (PK magic), not the
        // encrypted 'BWBK' envelope.
        final header = file.readAsBytesSync().sublist(0, 2);
        expect(header, [0x50, 0x4B]);

        expect(await settings.autoBackupLastRun(), isNotNull);
        expect(await settings.autoBackupLastError(), isNull);
        // Next run rolled a week forward: Sunday 2026-10-04 03:00 Manila.
        final nextRun = await settings.autoBackupNextRun();
        expect(
          nextRun!.isAtSameMomentAs(
            tz.TZDateTime(manila, 2026, 10, 4, 3).toUtc(),
          ),
          isTrue,
        );
        // The trigger was refreshed to the new next run.
        expect(
          fake.scheduled.where((s) => s.id == NotificationIds.autoBackup),
          hasLength(1),
        );
      },
    );

    test('keep-last-N pruning spares manual backups', () async {
      await settings.setAutoBackupEnabled(enabled: true);
      await settings.setAutoBackupNextRun(DateTime.utc(2026, 10));
      // Six old automatic backups plus one manual backup.
      for (final day in [23, 30]) {
        File(
          '${backupDir.path}/budgetwise-auto-backup-202608${day.toString().padLeft(2, '0')}-030000.bwbackup',
        ).writeAsBytesSync([1, 2, 3]);
      }
      for (final day in [6, 13, 20, 27]) {
        File(
          '${backupDir.path}/budgetwise-auto-backup-202609${day.toString().padLeft(2, '0')}-030000.bwbackup',
        ).writeAsBytesSync([1, 2, 3]);
      }
      final manual = File(
        '${backupDir.path}/budgetwise-backup-20260901-030000.bwbackup',
      )..writeAsBytesSync([9, 9, 9]);

      final result = await engine.runDueBackup(now: DateTime(2026, 10, 2, 10));
      expect(result.status, AutoBackupRunStatus.ran);
      // 7 automatic files existed (6 old + 1 new), keep 4 -> 3 pruned.
      expect(result.prunedCount, 3);
      expect(await autoBackupFiles(), hasLength(4));
      expect(manual.existsSync(), isTrue);
    });

    test('unwritable folder disables with a clear error', () async {
      await settings.setAutoBackupEnabled(enabled: true);
      // A path nested under a regular file can never become a
      // directory, even for root.
      final blocker = File('${tmp.path}/blocker')..writeAsStringSync('x');
      await settings.setAutoBackupDirectory('${blocker.path}/sub');

      final result = await engine.runBackupNow(now: DateTime(2026, 10, 2, 10));
      expect(result.status, AutoBackupRunStatus.failed);
      expect(result.error, AutoBackupErrorCodes.folderUnwritable);
      expect(await settings.isAutoBackupEnabled(), isFalse);
      expect(
        await settings.autoBackupLastError(),
        AutoBackupErrorCodes.folderUnwritable,
      );
    });
  });

  group('runBackupNow', () {
    test('is blocked while disabled', () async {
      await settings.setAutoBackupEnabled(enabled: false);
      final result = await engine.runBackupNow(now: DateTime(2026, 10, 2, 10));
      expect(result.status, AutoBackupRunStatus.skippedDisabled);
      expect(await autoBackupFiles(), isEmpty);
    });

    test('ignores the schedule and rolls it forward', () async {
      await settings.setAutoBackupEnabled(enabled: true);
      // Next run is months away: still runs now.
      await settings.setAutoBackupNextRun(DateTime.utc(2026, 12));
      final result = await engine.runBackupNow(now: DateTime(2026, 10, 2, 10));
      expect(result.status, AutoBackupRunStatus.ran);
      expect(await autoBackupFiles(), hasLength(1));
      final nextRun = await settings.autoBackupNextRun();
      expect(
        nextRun!.isAtSameMomentAs(
          tz.TZDateTime(manila, 2026, 10, 4, 3).toUtc(),
        ),
        isTrue,
      );
    });
  });

  group('pruneOldBackups', () {
    test('no-ops on a missing folder', () async {
      await settings.setAutoBackupDirectory('${tmp.path}/missing');
      expect(await engine.pruneOldBackups(), 0);
    });
  });

  group('runDueBackup gating', () {
    test('skippedDisabled when the toggle is off (the default)', () async {
      expect(await settings.isAutoBackupEnabled(), isFalse);
      final result = await engine.runDueBackup();
      expect(result.status, equals(AutoBackupRunStatus.skippedDisabled));
    });
  });

  group('AutoBackupRunResult', () {
    test('toString names the status and file', () {
      const result = AutoBackupRunResult(
        status: AutoBackupRunStatus.ran,
        fileName: 'budgetwise-auto-backup-2026-10-04T030000.bwbackup',
        prunedCount: 1,
      );
      expect(result.toString(), contains('AutoBackupRunStatus.ran'));
      expect(
        result.toString(),
        contains('budgetwise-auto-backup-2026-10-04T030000.bwbackup'),
      );
    });
  });
}
