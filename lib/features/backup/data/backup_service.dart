import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/features/backup/data/backup_crypto.dart';
import 'package:budgetwise/features/backup/domain/backup_format.dart';
import 'package:drift/drift.dart';

/// Creates full backups: a ZIP of the database snapshot + attachments,
/// optionally AES-256-GCM encrypted with a user password.
///
/// The database snapshot is taken with `VACUUM INTO` against the *open*
/// database, so backup never requires closing the app and the snapshot is
/// always a consistent point-in-time copy (this also collapses the WAL,
/// so the snapshot is a single self-contained file). Attachments are
/// zipped from `attachmentsDir` when it exists.
class BackupService {
  /// Creates the service.
  const new();

  /// Builds a complete backup as bytes.
  ///
  /// [password] null or empty means no encryption. Throws
  /// [BackupException] with [BackupError.ioError] on filesystem failures.
  Future<Uint8List> createBackup({
    required AppDatabase db,
    required Directory attachmentsDir,
    String? password,
    DateTime? now,
    String? appVersion,
  }) async {
    final workDir = Directory.systemTemp.createTempSync('budgetwise-backup-');
    try {
      final snapshot = File('${workDir.path}/db.sqlite');
      await _snapshotDatabase(db, snapshot);

      final archive = Archive()
        ..addFile(
          ArchiveFile(
            backupDatabaseEntry,
            snapshot.lengthSync(),
            snapshot.readAsBytesSync(),
          ),
        );
      if (attachmentsDir.existsSync()) {
        _addAttachments(archive, attachmentsDir);
      }
      final manifest = BackupManifest(
        formatVersion: backupFormatVersion,
        schemaVersion: db.schemaVersion,
        appVersion: appVersion ?? 'unknown',
        createdAt: (now ?? DateTime.now()).toUtc(),
        encrypted: password != null && password.isNotEmpty,
      );
      final manifestBytes = utf8.encode(jsonEncode(manifest.toJson()));
      archive.addFile(
        ArchiveFile(backupManifestEntry, manifestBytes.length, manifestBytes),
      );

      final zipBytes = Uint8List.fromList(ZipEncoder().encode(archive));
      if (password == null || password.isEmpty) {
        return zipBytes;
      }
      return await encryptBackup(zipBytes, password);
    } on BackupException {
      rethrow;
    } on IOException catch (e) {
      throw BackupException(BackupError.ioError, e.toString());
    } finally {
      await _deleteQuietly(workDir);
    }
  }

  /// Consistent point-in-time snapshot of the live database.
  ///
  /// `VACUUM INTO` works on the open database (outside any transaction)
  /// and produces a compact, self-contained file — no WAL sidecars.
  Future<void> _snapshotDatabase(AppDatabase db, File target) async {
    final escaped = target.path.replaceAll("'", "''");
    try {
      await db.customStatement("VACUUM INTO '$escaped'");
    } on IOException catch (e) {
      throw BackupException(BackupError.ioError, e.toString());
    }
  }

  void _addAttachments(Archive archive, Directory dir) {
    for (final entity in dir.listSync(recursive: true)) {
      if (entity is! File) continue;
      final relative = entity.path.substring(dir.path.length + 1);
      // Skip anything that would escape the attachments prefix.
      if (relative.contains('..')) continue;
      final entryName =
          '$backupAttachmentsPrefix${relative.replaceAll(r'\', '/')}';
      archive.addFile(
        ArchiveFile(entryName, entity.lengthSync(), entity.readAsBytesSync()),
      );
    }
  }

  /// Suggested filename for a backup created at [now].
  String backupFilename({DateTime? now, bool encrypted = false}) {
    final t = now ?? DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final stamp =
        '${t.year}${two(t.month)}${two(t.day)}-'
        '${two(t.hour)}${two(t.minute)}${two(t.second)}';
    return 'budgetwise-backup-$stamp.$backupFileExtension';
  }
}

Future<void> _deleteQuietly(FileSystemEntity entity) async {
  try {
    if (entity.existsSync()) {
      entity.deleteSync(recursive: true);
    }
  } on Object {
    // Best effort: a stray temp dir is harmless.
  }
}
