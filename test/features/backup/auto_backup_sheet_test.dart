import 'dart:io';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/backup/data/auto_backup_engine.dart';
import 'package:budgetwise/features/backup/data/auto_backup_providers.dart';
import 'package:budgetwise/features/backup/data/backup_providers.dart';
import 'package:budgetwise/features/backup/data/backup_settings.dart';
import 'package:budgetwise/features/backup/presentation/auto_backup_sheet.dart';
import 'package:budgetwise/features/notifications/data/notification_providers.dart';
import 'package:budgetwise/features/notifications/data/notification_settings.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart';
import 'package:timezone/timezone.dart' as tz;

import '../notifications/fake_notifications_service.dart';

class _FakeFolderPicker implements AutoBackupFolderPicker {
  new(this.path);

  final String path;

  @override
  Future<String?> pickDirectory() async => path;
}

/// Test double for the engine: the widget test verifies the wiring
/// (button → engine → confirmation UI); the real file I/O is covered
/// by the engine tests, since awaited dart:io never completes in the
/// widget test's fake-async zone.
class _FakeAutoBackupEngine implements AutoBackupEngine {
  int runBackupNowCalls = 0;

  @override
  Future<AutoBackupRunResult> runBackupNow({DateTime? now}) async {
    runBackupNowCalls++;
    return const AutoBackupRunResult(
      status: AutoBackupRunStatus.ran,
      fileName: 'budgetwise-auto-backup-20261002-100000.bwbackup',
    );
  }

  @override
  Future<AutoBackupRunResult> runDueBackup({DateTime? now}) async {
    return const AutoBackupRunResult(status: AutoBackupRunStatus.skippedNotDue);
  }

  @override
  Future<void> rescheduleTrigger({DateTime? now}) async {}

  @override
  Future<int> pruneOldBackups({Directory? directory}) async => 0;
}

class _SheetEnv {
  new({
    required this.db,
    required this.settings,
    required this.tmp,
    required this.folder,
  });

  final AppDatabase db;
  final BackupSettings settings;
  final Directory tmp;
  final Directory folder;
}

/// Pumps the automatic-backup sheet.
///
/// NOTE: widget tests run in a fake-async zone where awaited dart:io
/// operations never complete, so all filesystem setup here is
/// synchronous.
Future<_SheetEnv> _pumpSheet(
  WidgetTester tester, {
  AutoBackupEngine? engine,
}) async {
  final tmp = Directory.systemTemp.createTempSync('auto-backup-sheet-test-');
  final dbFile = File('${tmp.path}/budgetwise.sqlite');
  final attachmentsDir = Directory('${tmp.path}/attachments')
    ..createSync(recursive: true);
  final folder = Directory('${tmp.path}/backups')..createSync(recursive: true);
  final db = AppDatabase(DatabaseConnection(NativeDatabase(dbFile)));
  final settings = BackupSettings(db.settingsDao);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        backupPathsProvider.overrideWith(
          (ref) async =>
              BackupPaths(dbFile: dbFile, attachmentsDir: attachmentsDir),
        ),
        autoBackupFolderPickerProvider.overrideWithValue(
          _FakeFolderPicker(folder.path),
        ),
        notificationsServiceProvider.overrideWithValue(
          FakeNotificationsService(),
        ),
        if (engine != null) autoBackupEngineProvider.overrideWithValue(engine),
      ],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: AutoBackupSheet()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return _SheetEnv(db: db, settings: settings, tmp: tmp, folder: folder);
}

Future<void> _closeSheet(WidgetTester tester, _SheetEnv env) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 10));
  await env.db.close();
  env.tmp.deleteSync(recursive: true);
}

void main() {
  late tz.Location manila;

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    initializeTimeZones();
    manila = tz.getLocation('Asia/Manila');
  });

  setUp(() {
    tz.setLocalLocation(manila);
  });

  group('AutoBackupSheet', () {
    testWidgets('toggle on reveals the schedule controls', (tester) async {
      final env = await _pumpSheet(tester);
      try {
        // Off by default: only the toggle row (plus the permanent
        // unencrypted-storage disclosure) is visible.
        expect(find.byKey(const Key('autoBackupToggle')), findsOneWidget);
        expect(
          find.text('Automatic backups are stored unencrypted.'),
          findsOneWidget,
        );
        expect(find.text('Day'), findsNothing);

        await tester.tap(find.byKey(const Key('autoBackupToggle')));
        await tester.pumpAndSettle();

        expect(await env.settings.isAutoBackupEnabled(), isTrue);
        expect(find.text('Day'), findsOneWidget);
        expect(find.text('Time'), findsOneWidget);
        expect(find.text('Backup folder'), findsOneWidget);
        expect(find.text('Backups to keep'), findsOneWidget);
        expect(
          find.text('Automatic backups are stored unencrypted.'),
          findsOneWidget,
        );
      } finally {
        await _closeSheet(tester, env);
      }
    });

    testWidgets('day chip changes the schedule', (tester) async {
      final env = await _pumpSheet(tester);
      try {
        await env.settings.setAutoBackupEnabled(enabled: true);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('autoBackupDay-3')));
        await tester.pumpAndSettle();

        expect(await env.settings.autoBackupDayOfWeek(), DateTime.wednesday);
      } finally {
        await _closeSheet(tester, env);
      }
    });

    testWidgets('keep stepper changes the keep count', (tester) async {
      final env = await _pumpSheet(tester);
      try {
        await env.settings.setAutoBackupEnabled(enabled: true);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('autoBackupKeepIncrease')));
        await tester.pumpAndSettle();
        expect(await env.settings.autoBackupKeepCount(), 5);

        await tester.tap(find.byKey(const Key('autoBackupKeepDecrease')));
        await tester.pumpAndSettle();
        expect(await env.settings.autoBackupKeepCount(), 4);
      } finally {
        await _closeSheet(tester, env);
      }
    });

    testWidgets('back up now delegates to the engine and confirms', (
      tester,
    ) async {
      // The fake engine stands in for the real one: its file I/O never
      // completes in the widget test's fake-async zone, and is covered
      // by the engine tests instead.
      final fakeEngine = _FakeAutoBackupEngine();
      final env = await _pumpSheet(tester, engine: fakeEngine);
      try {
        await env.settings.setAutoBackupEnabled(enabled: true);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('autoBackupRunNowButton')));
        await tester.pumpAndSettle();

        expect(fakeEngine.runBackupNowCalls, 1);
        expect(find.text('Backup saved'), findsOneWidget);
      } finally {
        await _closeSheet(tester, env);
      }
    });

    testWidgets('error card shows and choosing a folder clears it', (
      tester,
    ) async {
      final env = await _pumpSheet(tester);
      try {
        await env.settings.setAutoBackupLastError('folderUnwritable');
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('autoBackupErrorCard')), findsOneWidget);
        expect(find.textContaining('can’t be written to'), findsOneWidget);

        await tester.tap(
          find.byKey(const Key('autoBackupErrorChooseFolderButton')),
        );
        await tester.pumpAndSettle();

        expect(await env.settings.autoBackupLastError(), isNull);
        expect(find.byKey(const Key('autoBackupErrorCard')), findsNothing);
      } finally {
        await _closeSheet(tester, env);
      }
    });

    testWidgets('notifications-off hint appears when backups are on', (
      tester,
    ) async {
      final env = await _pumpSheet(tester);
      try {
        await env.settings.setAutoBackupEnabled(enabled: true);
        await NotificationSettings(env.db.settingsDao)
            .setEnabled(enabled: false);
        await tester.pumpAndSettle();

        expect(
          find.text('The weekly reminder needs notifications turned on.'),
          findsOneWidget,
        );
      } finally {
        await _closeSheet(tester, env);
      }
    });
  });
}
