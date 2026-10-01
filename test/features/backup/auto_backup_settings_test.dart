import 'dart:convert';

import 'package:budgetwise/core/database/daos/settings_dao.dart';
import 'package:budgetwise/features/backup/data/backup_settings.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// Typed accessors for the Phase 6 Task 4 auto-backup keys: defaults,
/// validation, and corrupt-row resilience.
void main() {
  late SettingsDao dao;
  late BackupSettings settings;

  setUp(() async {
    final db = openTestDatabase();
    dao = db.settingsDao;
    settings = BackupSettings(dao);
    addTearDown(db.close);
  });

  group('schedule keys', () {
    test('defaults: Sunday 03:00, no folder, no runs, no error', () async {
      expect(await settings.autoBackupDayOfWeek(), DateTime.sunday);
      expect(await settings.autoBackupTimeMinutes(), 3 * 60);
      expect(await settings.autoBackupDirectory(), isNull);
      expect(await settings.autoBackupLastRun(), isNull);
      expect(await settings.autoBackupNextRun(), isNull);
      expect(await settings.autoBackupLastError(), isNull);
      expect(await settings.isAutoBackupEnabled(), isFalse);
    });

    test('day/time roundtrip', () async {
      await settings.setAutoBackupDayOfWeek(DateTime.wednesday);
      await settings.setAutoBackupTimeMinutes(22 * 60 + 30);
      expect(await settings.autoBackupDayOfWeek(), DateTime.wednesday);
      expect(await settings.autoBackupTimeMinutes(), 22 * 60 + 30);
    });

    test('day out of range throws', () async {
      expect(() => settings.setAutoBackupDayOfWeek(0), throwsArgumentError);
      expect(() => settings.setAutoBackupDayOfWeek(8), throwsArgumentError);
    });

    test('time out of range throws', () async {
      expect(() => settings.setAutoBackupTimeMinutes(-1), throwsArgumentError);
      expect(
        () => settings.setAutoBackupTimeMinutes(24 * 60),
        throwsArgumentError,
      );
    });

    test('corrupt rows fall back to defaults', () async {
      await dao.setValue(BackupSettingKeys.autoBackupDayOfWeek, 'not-json');
      await dao.setValue(
        BackupSettingKeys.autoBackupTimeMinutes,
        jsonEncode(99 * 60),
      );
      await dao.setValue(BackupSettingKeys.autoBackupDirectory, jsonEncode(42));
      expect(await settings.autoBackupDayOfWeek(), DateTime.sunday);
      expect(await settings.autoBackupTimeMinutes(), 3 * 60);
      expect(await settings.autoBackupDirectory(), isNull);
    });

    test('directory roundtrip and clear', () async {
      await settings.setAutoBackupDirectory('/tmp/backups');
      expect(await settings.autoBackupDirectory(), '/tmp/backups');
      await settings.setAutoBackupDirectory(null);
      expect(await settings.autoBackupDirectory(), isNull);
    });

    test('last/next run roundtrip as UTC', () async {
      final run = DateTime.utc(2026, 10, 4, 3);
      await settings.setAutoBackupLastRun(run);
      await settings.setAutoBackupNextRun(run.add(const Duration(days: 7)));
      expect(await settings.autoBackupLastRun(), run);
      expect(
        await settings.autoBackupNextRun(),
        run.add(const Duration(days: 7)),
      );
      await settings.setAutoBackupLastRun(null);
      await settings.setAutoBackupNextRun(null);
      expect(await settings.autoBackupLastRun(), isNull);
      expect(await settings.autoBackupNextRun(), isNull);
    });

    test('last error roundtrip and clear', () async {
      await settings.setAutoBackupLastError('folderUnwritable');
      expect(await settings.autoBackupLastError(), 'folderUnwritable');
      await settings.setAutoBackupLastError(null);
      expect(await settings.autoBackupLastError(), isNull);
    });

    test('watchers emit updates', () async {
      final dayFuture = settings.watchAutoBackupDayOfWeek().skip(1).first;
      final timeFuture = settings.watchAutoBackupTimeMinutes().skip(1).first;
      final dirFuture = settings.watchAutoBackupDirectory().skip(1).first;
      await settings.setAutoBackupDayOfWeek(DateTime.monday);
      await settings.setAutoBackupTimeMinutes(60);
      await settings.setAutoBackupDirectory('/x');
      expect(await dayFuture, DateTime.monday);
      expect(await timeFuture, 60);
      expect(await dirFuture, '/x');
    });
  });
}
