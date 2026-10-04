import 'dart:io';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/features/security/data/database_encryption.dart';
import 'package:budgetwise/features/security/data/database_key_store.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

Uint8List testKey() =>
    Uint8List.fromList(List<int>.generate(databaseKeyLength, (i) => i));

Uint8List wrongKey() =>
    Uint8List.fromList(List<int>.generate(databaseKeyLength, (i) => 255 - i));

/// Seeds a small but representative dataset: settings rows, an account,
/// and a parent + child category.
Future<void> seedDatabase(AppDatabase db) async {
  await db.settingsDao.setValue('seed.k1', '"v1"');
  await db.settingsDao.setValue('seed.k2', '42');
  await db.accountsDao.createAccount(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'PHP',
    openingBalanceMinor: 10000,
  );
  final parentId = await db.categoriesDao.createCategory(
    name: 'Food',
    kind: CategoryKind.expense,
  );
  await db.categoriesDao.createCategory(
    name: 'Groceries',
    kind: CategoryKind.expense,
    parentId: parentId,
  );
}

/// Canonical projection of the seeded dataset.
///
/// Category ids are random UUIDs, so categories project to
/// `name|kind|hasParent` instead of raw ids.
Future<Map<String, Object>> readSeed(AppDatabase db) async {
  final accounts = await db.accountsDao.watchAccounts().first;
  final categories = await db.categoriesDao.watchCategories().first;
  return {
    'settings': {
      'seed.k1': await db.settingsDao.getValue('seed.k1'),
      'seed.k2': await db.settingsDao.getValue('seed.k2'),
    },
    'accounts': accounts
        .map((a) => '${a.name}|${a.currencyCode}|${a.openingBalanceMinor}')
        .toList(),
    'categories': categories
        .map((c) => '${c.name}|${c.kind.name}|${c.parentId != null}')
        .toList(),
  };
}

Future<File> createSeededFile(Directory dir) async {
  final file = File('${dir.path}/budgetwise.sqlite');
  final db = AppDatabase(DatabaseConnection(NativeDatabase(file)));
  await seedDatabase(db);
  await db.close();
  return file;
}

Future<int> pragmaUserVersion(AppDatabase db) async {
  final rows = await db.customSelect('PRAGMA user_version').get();
  return rows.first.read<int>('user_version');
}

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('db-encryption');
  });

  tearDown(() async {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  group('migrateDatabaseFile', () {
    test(
      'encrypt: file becomes opaque without the key, intact with it',
      () async {
        final file = await createSeededFile(dir);
        final key = testKey();
        final plainDb = AppDatabase(DatabaseConnection(NativeDatabase(file)));
        final before = await readSeed(plainDb);
        await plainDb.close();

        await migrateDatabaseFile(dbFile: file, key: key, encrypt: true);

        // Without the key the file is opaque.
        final raw = sqlite3.open(file.path);
        expect(
          () => raw.select('SELECT count(*) FROM sqlite_master'),
          throwsA(isA<SqliteException>()),
        );
        raw.close();

        // With the key the data is intact (opened through drift, so
        // schema-version handling is exercised too).
        final db = openEncryptedDatabase(file, key: key);
        expect(await readSeed(db), before);
        expect(await pragmaUserVersion(db), 9);
        await db.close();
      },
    );

    test('decrypt round trip preserves data and schema version', () async {
      final file = await createSeededFile(dir);
      final key = testKey();
      final plainDb = AppDatabase(DatabaseConnection(NativeDatabase(file)));
      final before = await readSeed(plainDb);
      await plainDb.close();

      await migrateDatabaseFile(dbFile: file, key: key, encrypt: true);
      await migrateDatabaseFile(dbFile: file, key: key, encrypt: false);

      // Plain SQLite again: opens without a key, data intact.
      final raw = sqlite3.open(file.path);
      expect(
        raw.select('SELECT count(*) FROM sqlite_master').first.values.first,
        greaterThan(0),
      );
      raw.close();

      final db = AppDatabase(DatabaseConnection(NativeDatabase(file)));
      expect(await readSeed(db), before);
      expect(await pragmaUserVersion(db), 9);
      await db.close();
    });

    test('encrypt without a key throws', () async {
      final file = await createSeededFile(dir);
      await expectLater(
        () => migrateDatabaseFile(dbFile: file, key: null, encrypt: true),
        throwsA(isA<DatabaseEncryptionException>()),
      );
    });

    test('decrypt without the current key throws', () async {
      final file = await createSeededFile(dir);
      await expectLater(
        () => migrateDatabaseFile(dbFile: file, key: null, encrypt: false),
        throwsA(isA<DatabaseEncryptionException>()),
      );
    });

    test(
      'failed export leaves the original file untouched and usable',
      () async {
        final file = await createSeededFile(dir);
        final beforeBytes = file.readAsBytesSync();
        final plainDb = AppDatabase(DatabaseConnection(NativeDatabase(file)));
        final before = await readSeed(plainDb);
        await plainDb.close();

        // Block the temp-file path: the export cannot write, so the
        // migration fails before the swap.
        Directory('${file.path}.migrate.tmp').createSync();

        await expectLater(
          () =>
              migrateDatabaseFile(dbFile: file, key: testKey(), encrypt: true),
          throwsA(isA<DatabaseEncryptionException>()),
        );

        expect(file.readAsBytesSync(), beforeBytes);
        final db = AppDatabase(DatabaseConnection(NativeDatabase(file)));
        expect(await readSeed(db), before);
        await db.close();
      },
    );
  });

  group('openEncryptedDatabase', () {
    test('wrong key is refused', () async {
      final file = await createSeededFile(dir);
      await migrateDatabaseFile(dbFile: file, key: testKey(), encrypt: true);
      expect(
        () => openEncryptedDatabase(file, key: wrongKey()),
        throwsA(isA<SqliteException>()),
      );
    });

    test('correct key opens the database', () async {
      final file = await createSeededFile(dir);
      final key = testKey();
      await migrateDatabaseFile(dbFile: file, key: key, encrypt: true);
      final db = openEncryptedDatabase(file, key: key);
      expect(await db.settingsDao.getValue('seed.k1'), '"v1"');
      await db.close();
    });
  });

  group('probeDatabaseEncryptionKey', () {
    test('plaintext file without a key probes to null', () async {
      final file = await createSeededFile(dir);
      final store = InMemoryDatabaseKeyStore();
      expect(
        await probeDatabaseEncryptionKey(dbFile: file, keyStore: store),
        isNull,
      );
    });

    test('encrypted file with the key probes to the key', () async {
      final file = await createSeededFile(dir);
      final key = testKey();
      await migrateDatabaseFile(dbFile: file, key: key, encrypt: true);
      final store = InMemoryDatabaseKeyStore();
      await store.writeKey(key);
      expect(
        await probeDatabaseEncryptionKey(dbFile: file, keyStore: store),
        key,
      );
    });

    test('stale key self-heals: cleared and probes to null', () async {
      // Simulates a crash between the key write and the file swap: the
      // key is stored but the file is still plaintext.
      final file = await createSeededFile(dir);
      final store = InMemoryDatabaseKeyStore();
      await store.writeKey(testKey());
      expect(
        await probeDatabaseEncryptionKey(dbFile: file, keyStore: store),
        isNull,
      );
      expect(await store.readKey(), isNull);
    });

    test('encrypted file without a key throws', () async {
      final file = await createSeededFile(dir);
      await migrateDatabaseFile(dbFile: file, key: testKey(), encrypt: true);
      final store = InMemoryDatabaseKeyStore();
      await expectLater(
        () => probeDatabaseEncryptionKey(dbFile: file, keyStore: store),
        throwsA(isA<DatabaseEncryptionException>()),
      );
    });

    test('missing file returns the stored key unchanged', () async {
      final store = InMemoryDatabaseKeyStore();
      final key = testKey();
      await store.writeKey(key);
      expect(
        await probeDatabaseEncryptionKey(
          dbFile: File('${dir.path}/nope.sqlite'),
          keyStore: store,
        ),
        key,
      );
    });
  });

  group('verifyDatabaseFile', () {
    test('passes on a good encrypted export', () async {
      final file = await createSeededFile(dir);
      final key = testKey();
      final temp = File('${dir.path}/enc.sqlite');
      exportDatabaseFile(dbFile: file, tempFile: temp, key: key, encrypt: true);
      await verifyDatabaseFile(file: temp, key: key);
    });

    test('fails with the wrong key', () async {
      final file = await createSeededFile(dir);
      final key = testKey();
      final temp = File('${dir.path}/enc.sqlite');
      exportDatabaseFile(dbFile: file, tempFile: temp, key: key, encrypt: true);
      await expectLater(
        () => verifyDatabaseFile(file: temp, key: wrongKey()),
        throwsA(isA<DatabaseEncryptionException>()),
      );
    });
  });

  group('DatabaseEncryptionException', () {
    test('carries a machine-readable code, never a user-facing message', () {
      const e = DatabaseEncryptionException(
        DatabaseEncryptionError.exportFailed,
      );
      expect(e.error, equals(DatabaseEncryptionError.exportFailed));
      // The string form is for logs, not the UI: it must not embed raw
      // details (those live on `cause`).
      expect(
        e.toString(),
        equals(
          'DatabaseEncryptionException(DatabaseEncryptionError.exportFailed)',
        ),
      );
      expect(e.cause, isNull);
      final withCause = DatabaseEncryptionException(
        DatabaseEncryptionError.swapFailed,
        StateError('x'),
      );
      expect(withCause.cause, isA<StateError>());
      // No raw exception text in the string form.
      expect(withCause.toString(), isNot(contains('Bad state')));
    });

    test('every code maps to a localized message (error UX audit)', () {
      // The UI helper maps every DatabaseEncryptionError to an ARB
      // string; this pins the codes so a new enum value without a
      // mapping fails loudly.
      expect(DatabaseEncryptionError.values, hasLength(6));
    });
  });
}
