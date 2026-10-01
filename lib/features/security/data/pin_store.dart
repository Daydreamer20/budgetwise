import 'dart:convert';

import 'package:budgetwise/features/security/domain/pin_crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Secure-storage key for the PIN hash JSON ([PinHash.toJson]).
const String pinStoreKey = 'budgetwise.pin.v1';

/// Persistent storage for the salted PIN hash.
///
/// The PIN itself is never stored — only the [PinHash] (salt + derived
/// key bytes). `flutter_secure_storage` keeps the value in the Android
/// Keystore / iOS Keychain.
abstract class PinStore {
  /// Reads the stored PIN hash, or null when no PIN is set.
  ///
  /// A missing or corrupt value reads as null (fail-closed: verify
  /// returns false when there is nothing to verify against).
  Future<PinHash?> readPinHash();

  /// Whether a PIN hash is stored.
  Future<bool> hasPin();

  /// Persists [hash], replacing any previous value.
  Future<void> writePinHash(PinHash hash);

  /// Removes the PIN hash.
  Future<void> clearPinHash();

  /// Removes everything this store holds (the forgot-PIN wipe).
  Future<void> deleteAll();
}

/// [PinStore] backed by `flutter_secure_storage`.
class SecurePinStore implements PinStore {
  /// Creates the store on [storage] (a default instance when omitted).
  new([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<PinHash?> readPinHash() async {
    final raw = await _storage.read(key: pinStoreKey);
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw);
      if (json is! Map<String, Object?>) return null;
      return PinHash.fromJson(json);
    } on FormatException {
      return null;
    } on PinValidationException {
      return null;
    }
  }

  @override
  Future<bool> hasPin() async => await readPinHash() != null;

  @override
  Future<void> writePinHash(PinHash hash) {
    return _storage.write(key: pinStoreKey, value: jsonEncode(hash.toJson()));
  }

  @override
  Future<void> clearPinHash() => _storage.delete(key: pinStoreKey);

  @override
  Future<void> deleteAll() => _storage.deleteAll();
}

/// In-memory [PinStore] for tests.
class InMemoryPinStore implements PinStore {
  PinHash? _hash;

  /// Whether [deleteAll] was called (lets tests assert the wipe path).
  bool deleteAllCalled = false;

  @override
  Future<PinHash?> readPinHash() async => _hash;

  @override
  Future<bool> hasPin() async => _hash != null;

  @override
  Future<void> writePinHash(PinHash hash) async {
    _hash = hash;
  }

  @override
  Future<void> clearPinHash() async {
    _hash = null;
  }

  @override
  Future<void> deleteAll() async {
    _hash = null;
    deleteAllCalled = true;
  }
}

/// The app's [PinStore].
///
/// Override with [InMemoryPinStore] in tests.
final Provider<PinStore> pinStoreProvider = Provider<PinStore>(
  (ref) => SecurePinStore(),
);
