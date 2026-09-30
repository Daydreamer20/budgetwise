import 'dart:io';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_database.dart';

/// Opens [AppDatabase] on a temp file, downgrades it to a genuine v1 shape
/// (app_meta + settings only, user_version 1, seeded data), closes it, and
/// reopens it — the reopen triggers the real v1 -> v2 migration.
Future<AppDatabase> openMigratedDatabase() async {
  final dir = await Directory.systemTemp.createTemp('budgetwise_migration');
  final file = File('${dir.path}/migration.db');

  final setup = AppDatabase(DatabaseConnection(NativeDatabase(file)));
  // Trigger onCreate (v2), then strip the v2 tables to get a v1-shaped DB.
  await setup.select(setup.appMeta).get();
  await setup.customStatement('DROP TABLE transactions');
  await setup.customStatement('DROP TABLE categories');
  await setup.customStatement('DROP TABLE accounts');
  await setup
      .into(setup.appMeta)
      .insert(
        const AppMetaCompanion(
          id: Value(1),
          schemaVersion: Value(1),
          installId: Value('install-1'),
        ),
      );
  await setup
      .into(setup.settings)
      .insert(
        const SettingsCompanion(
          key: Value('currency'),
          valueText: Value('"USD"'),
        ),
      );
  await setup.customStatement('PRAGMA user_version = 1');
  await setup.close();

  final db = AppDatabase(DatabaseConnection(NativeDatabase(file)));
  // First query triggers the v1 -> v2 migration.
  await db.select(db.accounts).get();
  return db;
}

void main() {
  group('migration v1 -> v2', () {
    test('preserves v1 data and creates the new tables', () async {
      final db = await openMigratedDatabase();
      addTearDown(db.close);

      // v1 data survived the migration.
      final meta = await db.select(db.appMeta).getSingle();
      expect(meta.id, 1);
      expect(meta.schemaVersion, 1);
      expect(meta.seededDefaults, isFalse);
      expect(meta.installId, 'install-1');

      final setting = await (db.select(
        db.settings,
      )..where((s) => s.key.equals('currency'))).getSingle();
      expect(setting.valueText, '"USD"');

      // New v2 tables exist and start empty.
      expect(await db.select(db.categories).get(), isEmpty);
      expect(await db.select(db.transactions).get(), isEmpty);

      // Schema version is stamped at 2.
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), 2);
    });

    test('fresh installs create the v2 schema directly', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      await db.select(db.transactions).get();

      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), 2);
    });
  });
}
