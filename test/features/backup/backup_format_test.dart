import 'dart:convert';
import 'dart:typed_data';

import 'package:budgetwise/features/backup/data/backup_service.dart';
import 'package:budgetwise/features/backup/domain/backup_format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BackupManifest', () {
    BackupManifest manifest() => BackupManifest(
      formatVersion: backupFormatVersion,
      schemaVersion: 8,
      appVersion: '1.0.0+1',
      createdAt: DateTime.utc(2026, 10, 2, 3, 5, 7),
      encrypted: true,
    );

    test('toJson/fromJson round-trips', () {
      final parsed = BackupManifest.fromJson(manifest().toJson());
      expect(parsed.formatVersion, backupFormatVersion);
      expect(parsed.schemaVersion, 8);
      expect(parsed.appVersion, '1.0.0+1');
      expect(parsed.createdAt, DateTime.utc(2026, 10, 2, 3, 5, 7));
      expect(parsed.encrypted, isTrue);
    });

    test('fromBytes parses the stored JSON', () {
      final bytes = Uint8List.fromList(
        utf8.encode(jsonEncode(manifest().toJson())),
      );
      final parsed = BackupManifest.fromBytes(bytes);
      expect(parsed.schemaVersion, 8);
      expect(parsed.encrypted, isTrue);
    });

    test('fromBytes rejects garbage', () {
      expect(
        () => BackupManifest.fromBytes(
          Uint8List.fromList(utf8.encode('not json')),
        ),
        throwsA(
          isA<BackupException>().having(
            (e) => e.error,
            'error',
            BackupError.corrupt,
          ),
        ),
      );
    });

    test('fromJson rejects missing/wrong-typed fields', () {
      for (final bad in [
        <String, Object?>{},
        {
          'formatVersion': '1',
          'schemaVersion': 8,
          'appVersion': 'x',
          'createdAt': '2026-10-02T03:05:07Z',
          'encrypted': false,
        },
        {
          'formatVersion': 1,
          'schemaVersion': 8,
          'appVersion': 'x',
          'createdAt': 'not-a-date',
          'encrypted': false,
        },
      ]) {
        expect(
          () => BackupManifest.fromJson(bad),
          throwsA(
            isA<BackupException>().having(
              (e) => e.error,
              'error',
              BackupError.corrupt,
            ),
          ),
          reason: 'input: $bad',
        );
      }
    });
  });

  group('BackupService.backupFilename', () {
    test('is timestamped with the .bwbackup extension', () {
      const service = BackupService();
      final name = service.backupFilename(now: DateTime(2026, 10, 2, 3, 5, 7));
      expect(name, 'budgetwise-backup-20261002-030507.bwbackup');
    });
  });
}
