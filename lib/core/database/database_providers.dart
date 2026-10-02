import 'dart:io';
import 'dart:typed_data';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/features/demo/data/demo_mode_state.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:sqlite3/sqlite3.dart';

/// The live SQLCipher key, or null when the database is not encrypted.
///
/// Seeded once at startup from secure storage (see `main.dart`, which
/// runs the encryption probe first so a stale key left by an interrupted
/// toggle migration is healed before anything opens the database).
/// Updated by the encryption toggle after a successful
/// migration; the database opener watches this to decide how to open the
/// file.
final StateProvider<Uint8List?> databaseKeyProvider = StateProvider<Uint8List?>(
  (ref) => null,
);

/// The live database file.
///
/// Overridden in `main.dart` with the resolved path — `path_provider` is
/// async, so the file cannot be resolved synchronously in a provider
/// default. Tests override the database openers with in-memory databases
/// and never read this provider.
final Provider<File> databaseFileProvider = Provider<File>(
  (ref) => throw UnimplementedError(
    'databaseFileProvider must be overridden in main()',
  ),
);

/// Reactive encryption state for the settings UI.
final Provider<bool> isDatabaseEncryptedProvider = Provider<bool>(
  (ref) => ref.watch(databaseKeyProvider) != null,
);

String _hexEncode(Uint8List bytes) {
  final buffer = StringBuffer();
  for (final byte in bytes) {
    buffer.write(byte.toRadixString(16).padLeft(2, '0'));
  }
  return buffer.toString();
}

/// SQL `PRAGMA key` literal for [key] using the hex-key form.
///
/// Hex has no quoting pitfalls (unlike a passphrase string), so the key
/// can never break out of the literal.
String sqlCipherKeyLiteral(Uint8List key) => '"x\'${_hexEncode(key)}\'"';

/// Opens [file] with SQLCipher encryption using [key] and returns it as an
/// [AppDatabase].
///
/// [key] is the raw 32-byte key, applied via `PRAGMA key` in the hex-key
/// form and verified with a probe query before the database is returned.
///
/// Throws [SqliteException] when the key does not open the database.
AppDatabase openEncryptedDatabase(File file, {required Uint8List key}) {
  final raw = sqlite3.open(file.path);
  try {
    raw
      ..execute('PRAGMA key = ${sqlCipherKeyLiteral(key)}')
      ..select('SELECT count(*) FROM sqlite_master');
  } on Object {
    raw.close();
    rethrow;
  }
  return AppDatabase(NativeDatabase.opened(raw));
}

/// Opens the real (non-demo) database.
///
/// Plain SQLite while [databaseKeyProvider] holds no key; SQLCipher with
/// the stored key once the encryption toggle has migrated the file. The
/// key is seeded at startup (see `main.dart`). The demo sandbox database
/// always stays plain SQLite.
///
/// Overridden in tests with an in-memory database.
final Provider<AppDatabase Function()> realDatabaseOpenerProvider =
    Provider<AppDatabase Function()>((ref) {
      final key = ref.watch(databaseKeyProvider);
      if (key == null) {
        return AppDatabase.open;
      }
      final file = ref.read(databaseFileProvider);
      return () => openEncryptedDatabase(file, key: key);
    });

/// The app's [AppDatabase], opened once per [ProviderScope].
///
/// Demo-aware: while [demoModeActiveProvider] is true this resolves to
/// the separate demo database file (see [demoDatabaseName]), so the whole
/// UI transparently reads demo data; exiting demo mode rebuilds it back
/// onto the real database.
///
/// Widget and unit tests override the opener providers with in-memory
/// instances (see `test/core/database/test_database.dart`).
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final open = ref.watch(demoModeActiveProvider)
      ? ref.watch(demoDatabaseOpenerProvider)
      : ref.watch(realDatabaseOpenerProvider);
  final db = open();
  ref.onDispose(db.close);
  return db;
});
