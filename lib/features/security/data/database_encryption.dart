import 'dart:io';
import 'dart:math';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/storage/app_directories.dart';
import 'package:budgetwise/features/security/data/database_key_store.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqlite3/sqlite3.dart';

/// Machine-readable database-encryption failure reasons.
///
/// The UI maps each code to a localized, user-meaningful message; raw
/// SQLite errors and file paths never reach the user. The underlying
/// error is kept on [DatabaseEncryptionException.cause] for logs and
/// diagnostics only.
enum DatabaseEncryptionError {
  /// The database file can't be opened and no encryption key is stored.
  cannotOpen,

  /// The database is encrypted but the stored key doesn't open it.
  keyMismatch,

  /// The export step of the toggle migration failed.
  exportFailed,

  /// The migrated file failed its integrity or schema verification.
  verificationFailed,

  /// Swapping the migrated file over the live file failed.
  swapFailed,

  /// Anything else (defensive; includes internal key-state misuse).
  operationFailed,
}

/// Thrown for any database-encryption failure.
///
/// A dedicated exception (never [ArgumentError]) per the codebase's
/// `avoid_catching_errors` convention. Failures surface to the user via
/// the settings toggle's error SnackBar, which maps [error] to a
/// localized message; the migration itself is designed so a failure
/// always leaves the original database file untouched and usable.
class DatabaseEncryptionException implements Exception {
  /// Creates the exception with [error] and an optional [cause].
  const new(this.error, [this.cause]);

  /// Machine-readable reason; the UI turns it into a localized message.
  final DatabaseEncryptionError error;

  /// The underlying error, if any (logs/diagnostics only, never UI).
  final Object? cause;

  @override
  String toString() => 'DatabaseEncryptionException($error)';
}

/// The app's [DatabaseEncryptionService].
///
/// Override in tests with the real service on a temp file.
final Provider<DatabaseEncryptionService> databaseEncryptionServiceProvider =
    Provider<DatabaseEncryptionService>(DatabaseEncryptionService.new);

/// Generates a fresh 256-bit database key from a secure RNG.
Uint8List generateDatabaseKey() {
  final random = Random.secure();
  return Uint8List.fromList(
    List<int>.generate(databaseKeyLength, (_) => random.nextInt(256)),
  );
}

/// Reads the single integer of a one-row, one-column [ResultSet].
int _firstInt(ResultSet rows) {
  final value = rows.first.values.first;
  if (value is! int) {
    throw const DatabaseEncryptionException(
      DatabaseEncryptionError.verificationFailed,
    );
  }
  return value;
}

/// Single-quoted SQL string literal for [value].
String _quoteLiteral(String value) => "'${value.replaceAll("'", "''")}'";

/// Best-effort open probe: true when [file] opens (with [key] when given)
/// and answers a trivial query.
bool _probeOpen(File file, Uint8List? key) {
  final raw = sqlite3.open(file.path);
  try {
    if (key != null) {
      raw.execute('PRAGMA key = ${sqlCipherKeyLiteral(key)}');
    }
    raw.select('SELECT count(*) FROM sqlite_master');
    return true;
  } on SqliteException {
    return false;
  } finally {
    raw.close();
  }
}

/// Resolves which key (if any) opens [dbFile], self-healing stale state.
///
/// Reads the stored key from [keyStore] and probes the database file:
/// * no key + plaintext file → null (normal unencrypted startup);
/// * key + file opens with the key → the key (normal encrypted startup);
/// * key + file does NOT open with the key but opens without one → the
///   key is stale (a toggle migration was interrupted between the key
///   write and the file swap); the stale key is cleared and null is
///   returned so the app continues on the untouched original file;
/// * no key + file does not open without one → the file is encrypted but
///   the key is gone (secure storage was wiped): throws, the user must
///   restore from a backup.
///
/// A missing file (fresh install) returns the stored key unchanged —
/// there is nothing to probe yet.
Future<Uint8List?> probeDatabaseEncryptionKey({
  required File dbFile,
  required DatabaseKeyStore keyStore,
}) async {
  final stored = await keyStore.readKey();
  if (!dbFile.existsSync()) return stored;
  if (stored == null) {
    if (_probeOpen(dbFile, null)) return null;
    throw const DatabaseEncryptionException(DatabaseEncryptionError.cannotOpen);
  }
  if (_probeOpen(dbFile, stored)) return stored;
  if (_probeOpen(dbFile, null)) {
    // Stale key from an interrupted toggle: the file was never swapped.
    await keyStore.clearKey();
    return null;
  }
  throw const DatabaseEncryptionException(DatabaseEncryptionError.keyMismatch);
}

/// Exports [dbFile] to [tempFile], converting between plain SQLite and
/// SQLCipher encryption.
///
/// When [encrypt] is true, [key] encrypts the output; otherwise [key] is
/// the current key used to open the encrypted input and the output is
/// plain SQLite. `sqlcipher_export` copies schema and data but NOT the
/// `user_version` header, so it is restored explicitly afterwards —
/// without this, drift would re-run `onCreate` on the migrated file.
///
/// Throws [DatabaseEncryptionException] on any failure; the input file is
/// never mutated.
void exportDatabaseFile({
  required File dbFile,
  required File tempFile,
  required Uint8List? key,
  required bool encrypt,
}) {
  if (encrypt && key == null) {
    throw const DatabaseEncryptionException(
      DatabaseEncryptionError.operationFailed,
    );
  }
  if (!encrypt && key == null) {
    throw const DatabaseEncryptionException(
      DatabaseEncryptionError.operationFailed,
    );
  }
  final src = sqlite3.open(dbFile.path);
  try {
    if (!encrypt) {
      src.execute('PRAGMA key = ${sqlCipherKeyLiteral(key!)}');
    }
    // Fail fast: a wrong key (or an encrypted file opened without one)
    // surfaces here as NOTADB before anything is written.
    src
      ..select('SELECT count(*) FROM sqlite_master')
      ..execute('PRAGMA wal_checkpoint(TRUNCATE)');
    final userVersion = _firstInt(src.select('PRAGMA user_version'));
    final targetKey = encrypt ? sqlCipherKeyLiteral(key!) : "''";
    src.execute(
      'ATTACH DATABASE ${_quoteLiteral(tempFile.path)} '
      'AS migrate_target KEY $targetKey',
    );
    try {
      src
        ..execute("SELECT sqlcipher_export('migrate_target')")
        ..execute('PRAGMA migrate_target.user_version = $userVersion');
    } finally {
      src.execute('DETACH DATABASE migrate_target');
    }
  } on SqliteException catch (error) {
    throw DatabaseEncryptionException(
      DatabaseEncryptionError.exportFailed,
      error,
    );
  } finally {
    src.close();
  }
}

/// Verifies a migrated database file before it replaces the live file.
///
/// Runs `PRAGMA quick_check`, requires a non-empty schema, then opens the
/// file through drift ([AppDatabase]) so schema-version handling and table
/// mappings are exercised while the original is still in place.
///
/// Throws [DatabaseEncryptionException] on any failure.
Future<void> verifyDatabaseFile({
  required File file,
  required Uint8List? key,
}) async {
  final raw = sqlite3.open(file.path);
  try {
    if (key != null) {
      raw.execute('PRAGMA key = ${sqlCipherKeyLiteral(key)}');
    }
    final check = raw.select('PRAGMA quick_check');
    final ok =
        check.isNotEmpty && check.every((row) => row.values.first == 'ok');
    if (!ok) {
      throw const DatabaseEncryptionException(
        DatabaseEncryptionError.verificationFailed,
      );
    }
    final tableCount = _firstInt(
      raw.select('SELECT count(*) FROM sqlite_master'),
    );
    if (tableCount == 0) {
      throw const DatabaseEncryptionException(
        DatabaseEncryptionError.verificationFailed,
      );
    }
  } on SqliteException catch (error) {
    throw DatabaseEncryptionException(
      DatabaseEncryptionError.verificationFailed,
      error,
    );
  } finally {
    raw.close();
  }
  final db = key == null
      ? AppDatabase(DatabaseConnection(NativeDatabase(file)))
      : openEncryptedDatabase(file, key: key);
  try {
    await db.customSelect('SELECT count(*) AS c FROM app_meta').get();
  } on Object catch (error) {
    throw DatabaseEncryptionException(
      DatabaseEncryptionError.verificationFailed,
      error,
    );
  } finally {
    await db.close();
  }
}

/// Swaps [replacementFile] over [liveFile], keeping a rollback copy until
/// the swap succeeds.
///
/// The original is first renamed to [rollbackFile]; if the replacement
/// rename then fails, the rollback copy is restored. Only after both
/// renames succeed is the rollback copy deleted. File IO is synchronous
/// so the migration also completes inside widget-test FakeAsync zones
/// (awaited dart:io never completes there).
///
/// Throws [DatabaseEncryptionException] on failure.
void swapDatabaseFile({
  required File liveFile,
  required File replacementFile,
  required File rollbackFile,
}) {
  try {
    liveFile.renameSync(rollbackFile.path);
  } on Object catch (error) {
    throw DatabaseEncryptionException(
      DatabaseEncryptionError.swapFailed,
      error,
    );
  }
  try {
    replacementFile.renameSync(liveFile.path);
  } on Object catch (error) {
    try {
      rollbackFile.renameSync(liveFile.path);
    } on Object catch (restoreError) {
      throw DatabaseEncryptionException(
        DatabaseEncryptionError.swapFailed,
        // Both failures matter for diagnostics; the user-facing message
        // stays generic (no file paths or OS errors).
        _SwapFailure(error, restoreError),
      );
    }
    throw DatabaseEncryptionException(
      DatabaseEncryptionError.swapFailed,
      error,
    );
  }
  rollbackFile.deleteSync();
}

/// Pairs the original swap error with the rollback-restore error for
/// diagnostics. Never shown to the user.
class _SwapFailure {
  /// Creates the pair.
  const new(this.swapError, this.restoreError);

  /// The error from the swap itself.
  final Object swapError;

  /// The error from the rollback-restore attempt.
  final Object restoreError;

  @override
  String toString() => '_SwapFailure($swapError, $restoreError)';
}

/// Migrates [dbFile] between plain SQLite and SQLCipher encryption.
///
/// This is the full toggle migration: export to a temp file ([key] is the
/// new key when [encrypt] is true, the current key otherwise), verify the
/// temp file, then atomically swap it over the original with a rollback
/// copy. Stale temp/rollback artifacts from an interrupted run are
/// removed first. Any failure before the swap leaves the original file
/// untouched; a failure during the swap restores the rollback copy.
///
/// Throws [DatabaseEncryptionException] on any failure.
Future<void> migrateDatabaseFile({
  required File dbFile,
  required Uint8List? key,
  required bool encrypt,
}) async {
  final tempFile = File('${dbFile.path}.migrate.tmp');
  final rollbackFile = File('${dbFile.path}.migrate.rollback');
  for (final stale in <File>[tempFile, rollbackFile]) {
    if (stale.existsSync()) stale.deleteSync();
  }
  try {
    exportDatabaseFile(
      dbFile: dbFile,
      tempFile: tempFile,
      key: key,
      encrypt: encrypt,
    );
    // The export checkpointed; drop any leftover sidecars of the live file
    // so a stale WAL can never shadow the swapped file.
    for (final sidecar in databaseSidecars(dbFile)) {
      if (sidecar.existsSync()) sidecar.deleteSync();
    }
    await verifyDatabaseFile(file: tempFile, key: encrypt ? key : null);
    swapDatabaseFile(
      liveFile: dbFile,
      replacementFile: tempFile,
      rollbackFile: rollbackFile,
    );
  } finally {
    if (tempFile.existsSync()) tempFile.deleteSync();
  }
}

/// Orchestrates the SQLCipher at-rest encryption toggle.
///
/// The migration runs as: close the live database → write/clear the key
/// in secure storage → export + verify + swap the database file →
/// update [databaseKeyProvider] → invalidate [appDatabaseProvider] so the
/// whole app rebuilds on the migrated file.
///
/// The key is written to secure storage BEFORE the file swap: a crash
/// between the write and the swap leaves a stale key that
/// [probeDatabaseEncryptionKey] detects and clears on the next startup
/// (the file itself was never touched). The reverse order could brick the
/// database (encrypted file, no key). On migration failure the key write
/// is compensated and the untouched original file is reopened.
class DatabaseEncryptionService {
  /// Creates the service on the given Riverpod ref.
  new(this._ref);

  final Ref _ref;

  /// Toggles database encryption, migrating the database file.
  ///
  /// A no-op when the database is already in the requested state. Throws
  /// [DatabaseEncryptionException] on failure; the original database is
  /// left intact and usable in that case.
  Future<void> setEncryptionEnabled({required bool enable}) async {
    final previousKey = _ref.read(databaseKeyProvider);
    if (enable == (previousKey != null)) return;

    final keyStore = _ref.read(databaseKeyStoreProvider);
    final newKey = enable ? generateDatabaseKey() : null;

    final dbFile = _ref.read(databaseFileProvider);
    if (!dbFile.existsSync()) {
      // Fresh install: nothing to migrate, just record the key state.
      if (enable) {
        await keyStore.writeKey(newKey!);
      } else {
        await keyStore.clearKey();
      }
      _ref.read(databaseKeyProvider.notifier).state = newKey;
      return;
    }

    final liveDb = _ref.read(appDatabaseProvider);
    await liveDb.close();

    if (enable) {
      await keyStore.writeKey(newKey!);
    } else {
      await keyStore.clearKey();
    }
    try {
      await migrateDatabaseFile(
        dbFile: dbFile,
        // Decrypting needs the *current* key to open the encrypted file;
        // encrypting needs the new key.
        key: enable ? newKey : previousKey,
        encrypt: enable,
      );
    } catch (error) {
      // Compensate the key write (best effort — the startup probe also
      // self-heals a stale key), then reopen the untouched original.
      try {
        if (enable) {
          await keyStore.clearKey();
        } else if (previousKey != null) {
          await keyStore.writeKey(previousKey);
        }
      } on Object catch (compensateError) {
        debugPrint(
          'DatabaseEncryption: key compensation failed: $compensateError',
        );
      }
      _ref.invalidate(appDatabaseProvider);
      throw DatabaseEncryptionException(
        DatabaseEncryptionError.operationFailed,
        error,
      );
    }
    _ref.read(databaseKeyProvider.notifier).state = newKey;
    _ref.invalidate(appDatabaseProvider);
  }
}
