import 'dart:convert';
import 'dart:typed_data';

import 'package:budgetwise/features/security/domain/pin_crypto.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PinHash', () {
    // One deterministic hash for the read-only tests; hashing is
    // deliberately slow (210k PBKDF2 iterations), so it is shared.
    late PinHash hash;
    setUpAll(() async {
      hash = await PinHash.hashPin(
        '123456',
        salt: Uint8List.fromList(List<int>.generate(16, (i) => i)),
      );
    });

    test('constants match the security design', () {
      expect(pinLength, 6);
      expect(pinPbkdf2Iterations, 210000);
      expect(pinPbkdf2Bits, 256);
      expect(pinSaltLength, 16);
    });

    test('verify returns true for the correct PIN', () async {
      expect(await hash.verify('123456'), isTrue);
    });

    test('verify returns false for a wrong PIN', () async {
      expect(await hash.verify('654321'), isFalse);
    });

    test('verify returns false (never throws) for a malformed PIN', () async {
      expect(await hash.verify('12'), isFalse);
      expect(await hash.verify('abcdef'), isFalse);
      expect(await hash.verify(''), isFalse);
    });

    test('hashPin throws PinValidationException for a malformed PIN', () async {
      expect(
        () => PinHash.hashPin('12345'),
        throwsA(isA<PinValidationException>()),
      );
      expect(
        () => PinHash.hashPin('1234567'),
        throwsA(isA<PinValidationException>()),
      );
      expect(
        () => PinHash.hashPin('abcdef'),
        throwsA(isA<PinValidationException>()),
      );
    });

    test('JSON round-trip preserves the hash', () async {
      final restored = PinHash.fromJson(hash.toJson());
      expect(await restored.verify('123456'), isTrue);
      expect(await restored.verify('000000'), isFalse);
    });

    test('toJson uses base64 strings of the right lengths', () {
      final json = hash.toJson();
      expect(base64Decode(json['salt']! as String), hasLength(pinSaltLength));
      expect(
        base64Decode(json['hash']! as String),
        hasLength(pinPbkdf2Bits ~/ 8),
      );
    });

    test('fromJson throws PinValidationException on malformed input', () {
      expect(
        () => PinHash.fromJson(const <String, Object?>{}),
        throwsA(isA<PinValidationException>()),
      );
      expect(
        () => PinHash.fromJson(const <String, Object?>{
          'salt': '!!!',
          'hash': '!!!',
        }),
        throwsA(isA<PinValidationException>()),
      );
      expect(
        () => PinHash.fromJson(<String, Object?>{
          'salt': base64Encode(Uint8List(4)),
          'hash': base64Encode(Uint8List(4)),
        }),
        throwsA(isA<PinValidationException>()),
      );
    });

    test('fresh salts produce different hashes for the same PIN', () async {
      final other = await PinHash.hashPin('123456');
      // Uint8List has identity equality; compare bytes explicitly.
      final differences = List<int>.generate(
        pinSaltLength,
        (i) => other.salt[i] ^ hash.salt[i],
      );
      expect(differences.any((d) => d != 0), isTrue);
      expect(await other.verify('123456'), isTrue);
    });
  });
}
