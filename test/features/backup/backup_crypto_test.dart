import 'dart:typed_data';

import 'package:budgetwise/features/backup/data/backup_crypto.dart';
import 'package:budgetwise/features/backup/domain/backup_format.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _sampleZip() =>
    Uint8List.fromList(List<int>.generate(256, (i) => i % 251));

void main() {
  group('encryptBackup/decryptBackup', () {
    test('round-trips bytes', () async {
      final plain = _sampleZip();
      final encrypted = await encryptBackup(plain, 'correct horse');
      expect(isEncryptedBackup(encrypted), isTrue);
      expect(isEncryptedBackup(plain), isFalse);
      final decrypted = await decryptBackup(encrypted, 'correct horse');
      expect(decrypted, equals(plain));
    });

    test('wrong password throws wrongPasswordOrCorrupt', () async {
      final encrypted = await encryptBackup(_sampleZip(), 'right');
      expect(
        () => decryptBackup(encrypted, 'wrong'),
        throwsA(
          isA<BackupException>().having(
            (e) => e.error,
            'error',
            BackupError.wrongPasswordOrCorrupt,
          ),
        ),
      );
    });

    test('tampered ciphertext throws wrongPasswordOrCorrupt', () async {
      final encrypted = await encryptBackup(_sampleZip(), 'right');
      final tampered = Uint8List.fromList(encrypted);
      tampered[tampered.length - 20] ^= 0xFF;
      expect(
        () => decryptBackup(tampered, 'right'),
        throwsA(
          isA<BackupException>().having(
            (e) => e.error,
            'error',
            BackupError.wrongPasswordOrCorrupt,
          ),
        ),
      );
    });

    test('truncated envelope throws wrongPasswordOrCorrupt', () async {
      final encrypted = await encryptBackup(_sampleZip(), 'right');
      final truncated = encrypted.sublist(0, 40);
      expect(
        () => decryptBackup(truncated, 'right'),
        throwsA(
          isA<BackupException>().having(
            (e) => e.error,
            'error',
            BackupError.wrongPasswordOrCorrupt,
          ),
        ),
      );
    });

    test('non-backup bytes throw notABackup', () async {
      expect(
        () => decryptBackup(Uint8List.fromList([1, 2, 3, 4, 5]), 'pw'),
        throwsA(
          isA<BackupException>().having(
            (e) => e.error,
            'error',
            BackupError.notABackup,
          ),
        ),
      );
    });

    test('bad format version throws notABackup', () async {
      final encrypted = await encryptBackup(_sampleZip(), 'pw');
      final bad = Uint8List.fromList(encrypted);
      bad[backupMagic.length] = 99;
      expect(
        () => decryptBackup(bad, 'pw'),
        throwsA(
          isA<BackupException>().having(
            (e) => e.error,
            'error',
            BackupError.notABackup,
          ),
        ),
      );
    });

    test(
      'two encryptions of the same input differ (random salt+nonce)',
      () async {
        final a = await encryptBackup(_sampleZip(), 'pw');
        final b = await encryptBackup(_sampleZip(), 'pw');
        expect(a, isNot(equals(b)));
        // ...but both decrypt to the same plaintext.
        expect(
          await decryptBackup(a, 'pw'),
          equals(await decryptBackup(b, 'pw')),
        );
      },
    );

    test('unicode password round-trips', () async {
      final plain = _sampleZip();
      final encrypted = await encryptBackup(plain, 'pässwörd-🔐');
      expect(await decryptBackup(encrypted, 'pässwörd-🔐'), equals(plain));
    });

    test('empty password still encrypts (caller decides)', () async {
      final plain = _sampleZip();
      final encrypted = await encryptBackup(plain, '');
      expect(await decryptBackup(encrypted, ''), equals(plain));
    });
  });
}
