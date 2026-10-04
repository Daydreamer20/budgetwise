import 'dart:io';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/security/data/database_encryption.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

/// Exercises the production [realDatabaseOpenerProvider] branches that the
/// encryption-service tests bypass with their own opener override:
/// the deliberate [databaseFileProvider] throw, the unkeyed default, and
/// the keyed SQLCipher open.
void main() {
  test('databaseFileProvider throws until main() overrides it', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    // Riverpod wraps the provider's UnimplementedError in its own error
    // type (not part of the public API), so match on the message.
    expect(
      () => container.read(databaseFileProvider),
      throwsA(
        isA<Exception>().having(
          (e) => e.toString(),
          'toString',
          contains('databaseFileProvider must be overridden in main()'),
        ),
      ),
    );
  });

  test('unkeyed opener resolves without touching the filesystem', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    // Resolving the opener must not throw; actually opening would hit
    // path_provider, which has no plugin on the VM.
    final opener = container.read(realDatabaseOpenerProvider);
    expect(opener, isA<AppDatabase Function()>());
  });

  test('keyed opener opens the file with SQLCipher', () async {
    final dir = await Directory.systemTemp.createTemp('db-providers');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/budgetwise.sqlite');
    final key = generateDatabaseKey();

    final container = ProviderContainer(
      overrides: [
        databaseFileProvider.overrideWithValue(file),
        databaseKeyProvider.overrideWith((ref) => key),
      ],
    );
    addTearDown(container.dispose);

    final opener = container.read(realDatabaseOpenerProvider);
    final db = opener();
    await db.settingsDao.setValue('providers.k', '"providers-v"');
    await db.close();

    // The file is really encrypted: a plaintext open must fail on first
    // query (SQLCipher stores a random salt, not the SQLite magic).
    final raw = sqlite3.open(file.path);
    try {
      expect(
        () => raw.select('SELECT count(*) FROM sqlite_master'),
        throwsA(isA<SqliteException>()),
      );
    } finally {
      raw.close();
    }

    // Same key reopens and the value survives the round trip.
    final reopened = opener();
    expect(await reopened.settingsDao.getValue('providers.k'), '"providers-v"');
    await reopened.close();
  });
}
