import 'dart:io';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/backup/data/backup_service.dart';
import 'package:budgetwise/features/backup/data/restore_service.dart';
import 'package:budgetwise/features/backup/domain/backup_format.dart';
import 'package:budgetwise/features/security/data/database_encryption.dart';
import 'package:budgetwise/features/security/data/database_key_store.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

/// End-to-end tests of [DatabaseEncryptionService] against a real file
/// database on a [ProviderContainer] with an in-memory key store.
void main() {
  late Directory dir;
  late File dbFile;
  late ProviderContainer container;
  late InMemoryDatabaseKeyStore keyStore;

  Future<void> seedDatabase() async {
    final db = AppDatabase(DatabaseConnection(NativeDatabase(dbFile)));
    await db.settingsDao.setValue('svc.k', '"svc-v"');
    await db.close();
  }

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('db-encryption-svc');
    dbFile = File('${dir.path}/budgetwise.sqlite');
    await seedDatabase();
    keyStore = InMemoryDatabaseKeyStore();
    container = ProviderContainer(
      overrides: [
        databaseFileProvider.overrideWithValue(dbFile),
        databaseKeyStoreProvider.overrideWithValue(keyStore),
        // Point the real opener at the temp file, honoring the key like
        // the production default does.
        realDatabaseOpenerProvider.overrideWith((ref) {
          final key = ref.watch(databaseKeyProvider);
          if (key == null) {
            return () =>
                AppDatabase(DatabaseConnection(NativeDatabase(dbFile)));
          }
          return () => openEncryptedDatabase(dbFile, key: key);
        }),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test(
    'enable migrates, stores the key, and rebuilds the app database',
    () async {
      final service = container.read(databaseEncryptionServiceProvider);

      await service.setEncryptionEnabled(enable: true);

      // Key state is updated in the store and in the provider.
      final storedKey = await keyStore.readKey();
      expect(storedKey, isNotNull);
      expect(container.read(databaseKeyProvider), storedKey);
      expect(container.read(isDatabaseEncryptedProvider), isTrue);

      // The rebuilt app database reads through the key.
      final db = container.read(appDatabaseProvider);
      expect(await db.settingsDao.getValue('svc.k'), '"svc-v"');

      // The file on disk is actually encrypted.
      final raw = sqlite3.open(dbFile.path);
      expect(
        () => raw.select('SELECT count(*) FROM sqlite_master'),
        throwsA(isA<SqliteException>()),
      );
      raw.close();
    },
  );

  test('disable migrates back to plaintext and clears the key', () async {
    final service = container.read(databaseEncryptionServiceProvider);
    await service.setEncryptionEnabled(enable: true);

    await service.setEncryptionEnabled(enable: false);

    expect(await keyStore.readKey(), isNull);
    expect(container.read(databaseKeyProvider), isNull);
    expect(container.read(isDatabaseEncryptedProvider), isFalse);

    final db = container.read(appDatabaseProvider);
    expect(await db.settingsDao.getValue('svc.k'), '"svc-v"');

    final raw = sqlite3.open(dbFile.path);
    expect(
      raw.select('SELECT count(*) FROM sqlite_master').first.values.first,
      greaterThan(0),
    );
    raw.close();
  });

  test('already in the requested state is a no-op', () async {
    final service = container.read(databaseEncryptionServiceProvider);
    await service.setEncryptionEnabled(enable: false);
    expect(await keyStore.readKey(), isNull);

    await service.setEncryptionEnabled(enable: true);
    final key = await keyStore.readKey();
    await service.setEncryptionEnabled(enable: true);
    expect(await keyStore.readKey(), key);
  });

  test(
    'failed migration compensates the key and reopens the original',
    () async {
      final service = container.read(databaseEncryptionServiceProvider);

      // Block the temp-file path so the export fails before the swap.
      Directory('${dbFile.path}.migrate.tmp').createSync();
      final beforeBytes = dbFile.readAsBytesSync();

      await expectLater(
        () => service.setEncryptionEnabled(enable: true),
        throwsA(isA<DatabaseEncryptionException>()),
      );

      // The key write was compensated and the original file is untouched.
      expect(await keyStore.readKey(), isNull);
      expect(container.read(databaseKeyProvider), isNull);
      expect(dbFile.readAsBytesSync(), beforeBytes);

      // The app database is usable again on the original file.
      final db = container.read(appDatabaseProvider);
      expect(await db.settingsDao.getValue('svc.k'), '"svc-v"');
    },
  );

  test(
    'fresh install with no database file just records the key state',
    () async {
      final freshFile = File('${dir.path}/fresh.sqlite');
      final freshContainer = ProviderContainer(
        overrides: [
          databaseFileProvider.overrideWithValue(freshFile),
          databaseKeyStoreProvider.overrideWithValue(keyStore),
          realDatabaseOpenerProvider.overrideWith((ref) {
            final key = ref.watch(databaseKeyProvider);
            if (key == null) {
              return () =>
                  AppDatabase(DatabaseConnection(NativeDatabase(freshFile)));
            }
            return () => openEncryptedDatabase(freshFile, key: key);
          }),
        ],
      );
      addTearDown(freshContainer.dispose);

      final service = freshContainer.read(databaseEncryptionServiceProvider);
      await service.setEncryptionEnabled(enable: true);

      expect(await keyStore.readKey(), isNotNull);
      expect(freshContainer.read(isDatabaseEncryptedProvider), isTrue);
    },
  );

  test(
    'backup of an encrypted database stages and restores with the key',
    () async {
      final service = container.read(databaseEncryptionServiceProvider);
      await service.setEncryptionEnabled(enable: true);
      final key = await keyStore.readKey();
      expect(key, isNotNull);

      // Back up the live (encrypted) database: VACUUM INTO copies the
      // ciphertext pages, so the backup contains an encrypted file.
      const backupService = BackupService();
      final attachments = Directory('${dir.path}/attachments');
      final bytes = await backupService.createBackup(
        db: container.read(appDatabaseProvider),
        attachmentsDir: attachments,
      );

      const restoreService = RestoreService();
      final liveDb = container.read(appDatabaseProvider);

      // Without the key the encrypted backup does not stage.
      await expectLater(
        () => restoreService.stageRestore(
          bytes: bytes,
          password: null,
          currentSchemaVersion: liveDb.schemaVersion,
        ),
        throwsA(isA<BackupException>()),
      );

      // With the key it stages and validates.
      final staged = await restoreService.stageRestore(
        bytes: bytes,
        password: null,
        currentSchemaVersion: liveDb.schemaVersion,
        encryptionKey: key,
      );
      try {
        final target = File('${dir.path}/restored.sqlite');
        final report = await restoreService.applyStagedRestore(
          staged: staged,
          liveDb: liveDb,
          liveDbFile: target,
          liveAttachmentsDir: attachments,
        );
        expect(report, isNotNull);

        // The restored file is encrypted and holds the data.
        final restored = openEncryptedDatabase(target, key: key!);
        expect(await restored.settingsDao.getValue('svc.k'), '"svc-v"');
        await restored.close();
      } finally {
        await restoreService.disposeStaged(staged);
      }
    },
  );
}
