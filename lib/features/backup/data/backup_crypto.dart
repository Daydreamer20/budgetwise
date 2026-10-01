import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:budgetwise/features/backup/domain/backup_format.dart';
import 'package:cryptography/cryptography.dart';

/// AES-256-GCM envelope for encrypted backups.
///
/// Key derivation: PBKDF2-HMAC-SHA-256, 210,000 iterations, 16-byte random
/// salt, 256-bit key. A fresh random 12-byte nonce is generated per
/// backup. Authentication is via the GCM tag, so a wrong password and a
/// corrupted file both surface as [BackupError.wrongPasswordOrCorrupt] —
/// they are cryptographically indistinguishable, and the error message
/// says exactly that.
///
/// Iterations were benchmarked at ~1.2 s of pure-Dart PBKDF2 on the dev
/// VM; on-device (infrequent backup/restore operations) that latency is
/// acceptable, and the count is recorded in the manifest-independent
/// constant below so a future version can bump it deliberately.

/// PBKDF2 iteration count for backup encryption.
const int backupPbkdf2Iterations = 210000;

/// PBKDF2-derived key length in bits (AES-256).
const int backupPbkdf2Bits = 256;

/// Returns true when [bytes] start with the encrypted-backup magic.
bool isEncryptedBackup(Uint8List bytes) {
  if (bytes.length < backupMagic.length + 1) return false;
  for (var i = 0; i < backupMagic.length; i++) {
    if (bytes[i] != backupMagic[i]) return false;
  }
  return true;
}

Pbkdf2 _pbkdf2() => Pbkdf2.hmacSha256(
  iterations: backupPbkdf2Iterations,
  bits: backupPbkdf2Bits,
);

AesGcm _aesGcm() => AesGcm.with256bits();

Uint8List _randomBytes(int length) {
  final random = Random.secure();
  return Uint8List.fromList(
    List<int>.generate(length, (_) => random.nextInt(256)),
  );
}

/// Derives the AES-256 key for [password] and [salt].
Future<SecretKey> deriveBackupKey(String password, Uint8List salt) {
  return _pbkdf2().deriveKey(
    secretKey: SecretKey(utf8.encode(password)),
    nonce: salt,
  );
}

/// Wraps [zipBytes] in the encrypted envelope.
///
/// Layout: magic (4) | format version (1) | salt (16) | AES-GCM
/// concatenation (12-byte nonce | ciphertext | 16-byte tag).
Future<Uint8List> encryptBackup(Uint8List zipBytes, String password) async {
  final salt = _randomBytes(backupSaltLength);
  final key = await deriveBackupKey(password, salt);
  final box = await _aesGcm().encrypt(zipBytes, secretKey: key);
  key.destroy();
  final concat = box.concatenation();
  final out = Uint8List(
    backupMagic.length + 1 + backupSaltLength + concat.length,
  );
  var offset = 0;
  out.setRange(offset, offset + backupMagic.length, backupMagic);
  offset += backupMagic.length;
  out[offset++] = backupFormatVersion;
  out.setRange(offset, offset + salt.length, salt);
  offset += salt.length;
  out.setRange(offset, offset + concat.length, concat);
  return out;
}

/// Unwraps an encrypted envelope; throws [BackupException].
///
/// [BackupError.notABackup] when the magic/version is wrong,
/// [BackupError.wrongPasswordOrCorrupt] when GCM authentication fails.
Future<Uint8List> decryptBackup(Uint8List bytes, String password) async {
  if (!isEncryptedBackup(bytes)) {
    throw const BackupException(BackupError.notABackup);
  }
  final headerLength = backupMagic.length + 1 + backupSaltLength;
  if (bytes[backupMagic.length] != backupFormatVersion) {
    throw const BackupException(
      BackupError.notABackup,
      'Unsupported backup format version',
    );
  }
  if (bytes.length <= headerLength + 12 + 16) {
    // Too short to hold nonce + tag.
    throw const BackupException(BackupError.wrongPasswordOrCorrupt);
  }
  final salt = bytes.sublist(
    backupMagic.length + 1,
    backupMagic.length + 1 + backupSaltLength,
  );
  final concat = bytes.sublist(headerLength);
  final key = await deriveBackupKey(password, salt);
  try {
    final box = SecretBox.fromConcatenation(
      concat,
      nonceLength: 12,
      macLength: 16,
    );
    final clear = await _aesGcm().decrypt(box, secretKey: key);
    return Uint8List.fromList(clear);
  } on SecretBoxAuthenticationError {
    throw const BackupException(BackupError.wrongPasswordOrCorrupt);
  } finally {
    key.destroy();
  }
}
