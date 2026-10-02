import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Secure-storage key for the SQLCipher database key (base64, 32 bytes).
///
/// The key's *presence* is the encryption flag: a stored key means the
/// database file is encrypted, no stored key means plain SQLite. A single
/// value (rather than a separate boolean flag) keeps the state free of
/// torn writes — there is no flag/key pair that can disagree.
const String databaseKeyStoreKey = 'budgetwise.dbkey.v1';

/// Persistent storage for the SQLCipher database encryption key.
///
/// The key is a random 256-bit value generated when the user enables the
/// encryption toggle; it is never derived from the PIN and never leaves
/// secure storage except to be handed to SQLCipher (`PRAGMA key`) when the
/// database is opened. `flutter_secure_storage` keeps the value in the
/// Android Keystore / iOS Keychain.
abstract class DatabaseKeyStore {
  /// Reads the stored key, or null when encryption is disabled.
  ///
  /// A missing or corrupt value reads as null (fail-open to plaintext:
  /// the startup probe treats "no key" as "plain SQLite" and self-heals a
  /// stale key left by an interrupted toggle).
  Future<Uint8List?> readKey();

  /// Whether a key is stored (i.e. encryption is enabled).
  Future<bool> hasKey();

  /// Persists [key], replacing any previous value.
  Future<void> writeKey(Uint8List key);

  /// Removes the key (disables encryption).
  Future<void> clearKey();

  /// Removes everything this store holds (the forgot-PIN wipe).
  Future<void> deleteAll();
}

/// [DatabaseKeyStore] backed by `flutter_secure_storage`.
class SecureDatabaseKeyStore implements DatabaseKeyStore {
  /// Creates the store on [storage] (a default instance when omitted).
  new([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<Uint8List?> readKey() async {
    final raw = await _storage.read(key: databaseKeyStoreKey);
    if (raw == null) return null;
    try {
      final bytes = base64Decode(raw);
      return bytes.length == databaseKeyLength ? bytes : null;
    } on FormatException {
      return null;
    }
  }

  @override
  Future<bool> hasKey() async => await readKey() != null;

  @override
  Future<void> writeKey(Uint8List key) {
    assert(key.length == databaseKeyLength, 'Database key must be 32 bytes');
    return _storage.write(key: databaseKeyStoreKey, value: base64Encode(key));
  }

  @override
  Future<void> clearKey() => _storage.delete(key: databaseKeyStoreKey);

  @override
  Future<void> deleteAll() => _storage.deleteAll();
}

/// In-memory [DatabaseKeyStore] for tests.
class InMemoryDatabaseKeyStore implements DatabaseKeyStore {
  Uint8List? _key;

  /// Whether [deleteAll] was called (lets tests assert the wipe path).
  bool deleteAllCalled = false;

  @override
  Future<Uint8List?> readKey() async => _key;

  @override
  Future<bool> hasKey() async => _key != null;

  @override
  Future<void> writeKey(Uint8List key) async {
    _key = Uint8List.fromList(key);
  }

  @override
  Future<void> clearKey() async {
    _key = null;
  }

  @override
  Future<void> deleteAll() async {
    _key = null;
    deleteAllCalled = true;
  }
}

/// The app's [DatabaseKeyStore].
///
/// Override with [InMemoryDatabaseKeyStore] in tests.
final Provider<DatabaseKeyStore> databaseKeyStoreProvider =
    Provider<DatabaseKeyStore>((ref) => SecureDatabaseKeyStore());

/// Length in bytes of the SQLCipher database key (256 bits).
const int databaseKeyLength = 32;
