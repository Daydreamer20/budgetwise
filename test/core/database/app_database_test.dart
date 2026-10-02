import 'package:budgetwise/core/database/app_database.dart';
import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_database.dart';

void main() {
  group('AppDatabase', () {
    test('creates app_meta and settings tables on first run', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      await db
          .into(db.settings)
          .insert(
            const SettingsCompanion(
              key: Value('currency'),
              valueText: Value('"USD"'),
            ),
          );
      final setting = await (db.select(
        db.settings,
      )..where((s) => s.key.equals('currency'))).getSingle();
      expect(setting.valueText, '"USD"');

      await db
          .into(db.appMeta)
          .insert(
            const AppMetaCompanion(
              id: Value(1),
              schemaVersion: Value(2),
              installId: Value('test-install-id'),
            ),
          );
      final meta = await db.select(db.appMeta).getSingle();
      expect(meta.id, 1);
      expect(meta.schemaVersion, 2);
      expect(meta.seededDefaults, isFalse);
      expect(meta.installId, 'test-install-id');
    });

    test('creates the v2 tables on first run', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      expect(await db.select(db.accounts).get(), isEmpty);
      expect(await db.select(db.categories).get(), isEmpty);
      expect(await db.select(db.transactions).get(), isEmpty);
    });

    test('schema version is 9', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      // Trigger creation, then read the user_version pragma.
      await db.customSelect('SELECT 1').get();
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), 9);
    });
  });
}
