import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:meta/meta.dart';

/// PBKDF2 iteration count for PIN hashing.
///
/// PBKDF2-HMAC-SHA-256, 210,000 iterations, 256-bit output, 16-byte
/// random salt — the same count as the backup envelope
/// (`backupPbkdf2Iterations`): ~1.2 s of pure-Dart PBKDF2 on the dev VM,
/// acceptable for the infrequent PIN setup/verify path, and deliberately
/// expensive against offline brute force of the 6-digit PIN space.
const int pinPbkdf2Iterations = 210000;

/// PIN hash output length in bits.
const int pinPbkdf2Bits = 256;

/// PIN salt length in bytes.
const int pinSaltLength = 16;

/// Fixed PIN length in digits.
///
/// A fixed length keeps the unlock UX smooth (auto-submit on the last
/// digit) and avoids leaking the PIN length through the stored hash —
/// there is no length column anywhere.
const int pinLength = 6;

/// Thrown when a PIN does not meet the format rules.
///
/// A dedicated exception (never [ArgumentError]) per the codebase's
/// `avoid_catching_errors` convention.
class PinValidationException implements Exception {
  /// Creates the exception with [message].
  const new(this.message);

  /// Human-readable reason (a code string, never shown in the UI).
  final String message;

  @override
  String toString() => 'PinValidationException: $message';
}

/// A salted PIN hash, JSON-serializable for secure storage.
///
/// Only the salt and the derived key bytes are stored — the PIN itself
/// never touches disk.
@immutable
class PinHash {
  /// Creates a hash from its stored parts.
  const new({required this.salt, required this.hash});

  /// Deserializes; throws [PinValidationException] on malformed input.
  factory fromJson(Map<String, Object?> json) {
    final salt = json['salt'];
    final hash = json['hash'];
    if (salt is! String || hash is! String) {
      throw const PinValidationException('Malformed PIN hash JSON');
    }
    try {
      final saltBytes = base64Decode(salt);
      final hashBytes = base64Decode(hash);
      if (saltBytes.length != pinSaltLength ||
          hashBytes.length != pinPbkdf2Bits ~/ 8) {
        throw const PinValidationException('Malformed PIN hash lengths');
      }
      return PinHash(salt: saltBytes, hash: hashBytes);
    } on FormatException {
      throw const PinValidationException('Malformed PIN hash encoding');
    }
  }

  /// The random salt the hash was derived with.
  final Uint8List salt;

  /// The PBKDF2-derived key bytes.
  final Uint8List hash;

  /// Serializes to JSON-safe base64 strings.
  Map<String, Object> toJson() => <String, Object>{
    'salt': base64Encode(salt),
    'hash': base64Encode(hash),
  };

  /// Derives the hash for [pin], throwing [PinValidationException] when
  /// the PIN is not exactly [pinLength] ASCII digits.
  ///
  /// A fresh random salt is generated unless [salt] is given (tests pass
  /// a fixed salt for determinism).
  static Future<PinHash> hashPin(String pin, {Uint8List? salt}) async {
    _validatePin(pin);
    final effectiveSalt = salt ?? _randomBytes(pinSaltLength);
    final key = await Pbkdf2.hmacSha256(
      iterations: pinPbkdf2Iterations,
      bits: pinPbkdf2Bits,
    ).deriveKey(secretKey: SecretKey(utf8.encode(pin)), nonce: effectiveSalt);
    try {
      return PinHash(
        salt: effectiveSalt,
        hash: Uint8List.fromList(await key.extractBytes()),
      );
    } finally {
      key.destroy();
    }
  }

  /// Whether [pin] matches this hash (constant-time comparison).
  ///
  /// Returns false — never throws — for a malformed candidate PIN.
  Future<bool> verify(String pin) async {
    try {
      final candidate = await hashPin(pin, salt: salt);
      return _constantTimeEquals(candidate.hash, hash);
    } on PinValidationException {
      return false;
    }
  }

  /// Validates the PIN format.
  static void _validatePin(String pin) {
    if (pin.length != pinLength || int.tryParse(pin) == null) {
      throw const PinValidationException(
        'PIN must be exactly $pinLength digits',
      );
    }
  }

  static Uint8List _randomBytes(int length) {
    final random = Random.secure();
    return Uint8List.fromList(
      List<int>.generate(length, (_) => random.nextInt(256)),
    );
  }

  /// Constant-time byte comparison (no early exit on first difference).
  static bool _constantTimeEquals(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}
