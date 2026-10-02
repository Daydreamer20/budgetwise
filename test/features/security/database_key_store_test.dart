import 'dart:typed_data';

import 'package:budgetwise/features/security/data/database_encryption.dart';
import 'package:budgetwise/features/security/data/database_key_store.dart';
import 'package:flutter_test/flutter_test.dart';

/// Deterministic test key (not random — the RNG itself is covered below).
Uint8List testKey() {
  return Uint8List.fromList(List<int>.generate(databaseKeyLength, (i) => i));
}

void main() {
  group('InMemoryDatabaseKeyStore', () {
    late InMemoryDatabaseKeyStore store;

    setUp(() {
      store = InMemoryDatabaseKeyStore();
    });

    test('starts empty', () async {
      expect(await store.readKey(), isNull);
      expect(await store.hasKey(), isFalse);
    });

    test('write/read round trip preserves the key bytes', () async {
      final key = testKey();
      await store.writeKey(key);
      expect(await store.hasKey(), isTrue);
      expect(await store.readKey(), key);
    });

    test('write replaces the previous key', () async {
      await store.writeKey(testKey());
      final second = Uint8List.fromList(
        List<int>.generate(databaseKeyLength, (i) => 255 - i),
      );
      await store.writeKey(second);
      expect(await store.readKey(), second);
    });

    test('clearKey removes the key', () async {
      await store.writeKey(testKey());
      await store.clearKey();
      expect(await store.readKey(), isNull);
      expect(await store.hasKey(), isFalse);
    });

    test('deleteAll removes the key and records the call', () async {
      await store.writeKey(testKey());
      await store.deleteAll();
      expect(await store.readKey(), isNull);
      expect(store.deleteAllCalled, isTrue);
    });

    test('readKey returns a copy, not the stored instance', () async {
      final key = testKey();
      await store.writeKey(key);
      final read = (await store.readKey())!;
      expect(read, isNot(same(key)));
    });
  });

  group('generateDatabaseKey', () {
    test('is 32 bytes', () {
      expect(generateDatabaseKey().length, databaseKeyLength);
    });

    test('generates distinct keys', () {
      expect(generateDatabaseKey(), isNot(generateDatabaseKey()));
    });
  });
}
