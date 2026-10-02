import 'dart:io';

import 'package:archive/archive.dart';
import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/backup/data/backup_crypto.dart';
import 'package:budgetwise/features/backup/domain/backup_format.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';

/// A backup that passed validation and is staged on disk, ready to be
/// applied. Nothing about the live database has been touched yet.
class StagedRestore {
  /// Creates the staged restore.
  const new({
    required this.stagingDir,
    required this.stagedDbFile,
    required this.manifest,
  });

  /// Temp directory holding the extracted backup.
  final Directory stagingDir;

  /// The extracted (and migrated, if older) database file.
  final File stagedDbFile;

  /// The backup's manifest.
  final BackupManifest manifest;

  /// Whether the backup contains an attachments directory.
  bool get hasAttachments =>
      Directory('${stagingDir.path}/attachments').existsSync();
}

/// Report returned after a successful restore.
class RestoreReport {
  /// Creates the report.
  const new({required this.safetySnapshotPath, required this.manifest});

  /// Path of the pre-restore safety snapshot of the previous database.
  final String safetySnapshotPath;

  /// The manifest of the backup that was applied.
  final BackupManifest manifest;
}

/// Validates backups and applies them transactionally.
///
/// The restore is split in two: [stageRestore] does *all* fallible work
/// (decrypt, unzip, manifest + schema checks, DB integrity check) without
/// touching the live database; [applyStagedRestore] then performs the
/// swap. A corrupted archive or a wrong password therefore always fails
/// in [stageRestore], leaving zero partial state behind.
class RestoreService {
  /// Creates the service.
  const new();

  /// Validates [bytes] and stages the backup in a temp directory.
  ///
  /// [encryptionKey] is the current SQLCipher key when the live database
  /// is encrypted: backups are snapshots of the live file, so a backup
  /// taken while encryption is on contains an encrypted database and must
  /// be opened with the key for validation. A backup taken before
  /// encryption was enabled still stages as plain SQLite (the post-restore
  /// probe in the backup actions layer then syncs the key state).
  ///
  /// Throws [BackupException]:
  /// * [BackupError.notABackup] — not a BudgetWise backup at all.
  /// * [BackupError.needsPassword] — encrypted, no password supplied.
  /// * [BackupError.wrongPasswordOrCorrupt] — GCM auth failed (wrong
  ///   password or tampered file; indistinguishable by design).
  /// * [BackupError.corrupt] — bad ZIP, missing/foreign entries,
  ///   unreadable database.
  /// * [BackupError.newerSchema] — backup schema is newer than
  ///   [currentSchemaVersion]; refused, never partially applied.
  Future<StagedRestore> stageRestore({
    required Uint8List bytes,
    required String? password,
    required int currentSchemaVersion,
    Uint8List? encryptionKey,
  }) async {
    final zipBytes = await _unwrap(bytes, password);
    final archive = _decodeArchive(zipBytes);
    _validateEntries(archive);
    final manifest = _readManifest(archive);
    if (manifest.formatVersion != backupFormatVersion) {
      throw const BackupException(
        BackupError.notABackup,
        'Unsupported backup format version',
      );
    }
    if (manifest.schemaVersion > currentSchemaVersion) {
      throw BackupException(
        BackupError.newerSchema,
        'Backup schema v${manifest.schemaVersion} is newer than '
        'this app (v$currentSchemaVersion)',
      );
    }

    final stagingDir = await Directory.systemTemp.createTemp(
      'budgetwise-restore-',
    );
    try {
      for (final file in archive.files) {
        final target = File('${stagingDir.path}/${file.name}');
        target.parent.createSync(recursive: true);
        target.writeAsBytesSync(file.content as List<int>);
      }
      final dbFile = File('${stagingDir.path}/$backupDatabaseEntry');
      _checkSqliteHeader(dbFile, allowEncrypted: encryptionKey != null);
      // Open through the real AppDatabase so older schemas migrate via
      // the normal onUpgrade path, then verify structural integrity.
      // Any database failure here (SqliteException from a corrupt file,
      // drift validation, ...) is surfaced as a corrupt backup.
      final staged = _openStagedDatabase(dbFile, encryptionKey);
      try {
        final rows = await staged.customSelect('PRAGMA quick_check').get();
        final ok =
            rows.isNotEmpty &&
            rows.every((r) => r.read<String>('quick_check') == 'ok');
        if (!ok) {
          throw const BackupException(
            BackupError.corrupt,
            'Database integrity check failed',
          );
        }
      } on BackupException {
        rethrow;
      } on Object {
        throw const BackupException(
          BackupError.corrupt,
          'Database integrity check failed',
        );
      } finally {
        await staged.close();
      }
      return StagedRestore(
        stagingDir: stagingDir,
        stagedDbFile: dbFile,
        manifest: manifest,
      );
    } on Object {
      _deleteQuietlySync(stagingDir);
      rethrow;
    }
  }

  /// Applies a staged restore, replacing the live database.
  ///
  /// Steps: (1) take a pre-restore safety snapshot of the live DB via
  /// `VACUUM INTO` (older snapshots are pruned first, keep-last-1);
  /// (2) close the live database; (3) atomically rename the staged
  /// database over the live path; (4) swap the attachments directory the
  /// same way (snapshotted first). Each filesystem swap is a single
  /// rename, so every location is individually consistent; the safety
  /// snapshot guarantees nothing is unrecoverable.
  Future<RestoreReport> applyStagedRestore({
    required StagedRestore staged,
    required AppDatabase liveDb,
    required File liveDbFile,
    required Directory liveAttachmentsDir,
    DateTime? now,
  }) async {
    final stamp = _snapshotStamp(now ?? DateTime.now());
    try {
      _pruneSnapshots('${liveDbFile.path}.pre-restore.');
      final snapshotPath = '${liveDbFile.path}.pre-restore.$stamp';
      final escaped = snapshotPath.replaceAll("'", "''");
      await liveDb.customStatement("VACUUM INTO '$escaped'");
      await liveDb.close();

      for (final sidecar in ['-wal', '-shm']) {
        _deleteQuietlySync(File('${liveDbFile.path}$sidecar'));
      }
      await staged.stagedDbFile.rename(liveDbFile.path);

      _pruneSnapshots('${liveAttachmentsDir.path}.pre-restore.');
      if (liveAttachmentsDir.existsSync()) {
        await liveAttachmentsDir.rename(
          '${liveAttachmentsDir.path}.pre-restore.$stamp',
        );
      }
      final stagedAttachments = Directory(
        '${staged.stagingDir.path}/attachments',
      );
      if (stagedAttachments.existsSync()) {
        await stagedAttachments.rename(liveAttachmentsDir.path);
      }
      _deleteQuietlySync(staged.stagingDir);
      return RestoreReport(
        safetySnapshotPath: snapshotPath,
        manifest: staged.manifest,
      );
    } on IOException catch (e) {
      throw BackupException(BackupError.ioError, e.toString());
    }
  }

  /// Deletes a staged restore that will not be applied.
  Future<void> disposeStaged(StagedRestore staged) async {
    _deleteQuietlySync(staged.stagingDir);
  }

  Future<Uint8List> _unwrap(Uint8List bytes, String? password) async {
    if (isEncryptedBackup(bytes)) {
      if (password == null || password.isEmpty) {
        throw const BackupException(BackupError.needsPassword);
      }
      return await decryptBackup(bytes, password);
    }
    if (_looksLikeZip(bytes)) return bytes;
    throw const BackupException(BackupError.notABackup);
  }

  bool _looksLikeZip(Uint8List bytes) {
    return bytes.length >= 4 &&
        bytes[0] == 0x50 &&
        bytes[1] == 0x4B &&
        bytes[2] == 0x03 &&
        bytes[3] == 0x04;
  }

  Archive _decodeArchive(Uint8List zipBytes) {
    try {
      return ZipDecoder().decodeBytes(zipBytes);
    } on Object {
      throw const BackupException(BackupError.corrupt, 'Unzip failed');
    }
  }

  void _validateEntries(Archive archive) {
    var sawManifest = false;
    var sawDatabase = false;
    for (final file in archive.files) {
      final name = file.name;
      if (name.contains('..') ||
          name.startsWith('/') ||
          name.startsWith(r'\')) {
        throw const BackupException(
          BackupError.corrupt,
          'Archive entry escapes its directory',
        );
      }
      if (name == backupManifestEntry) {
        sawManifest = true;
      } else if (name == backupDatabaseEntry) {
        sawDatabase = true;
      } else if (name.startsWith(backupAttachmentsPrefix)) {
        // Attachment file.
      } else {
        throw BackupException(
          BackupError.corrupt,
          'Unexpected archive entry: $name',
        );
      }
    }
    if (!sawManifest || !sawDatabase) {
      throw const BackupException(
        BackupError.corrupt,
        'Archive is missing the manifest or database',
      );
    }
  }

  BackupManifest _readManifest(Archive archive) {
    final entry = archive.files.firstWhere(
      (f) => f.name == backupManifestEntry,
    );
    return BackupManifest.fromBytes(
      Uint8List.fromList(entry.content as List<int>),
    );
  }

  void _checkSqliteHeader(File dbFile, {required bool allowEncrypted}) {
    if (!dbFile.existsSync()) {
      throw const BackupException(
        BackupError.corrupt,
        'Database entry missing after extraction',
      );
    }
    final header = dbFile.openSync().readSync(16);
    const expected = 'SQLite format 3\x00';
    final actual = String.fromCharCodes(header);
    if (actual == expected) return;
    // A SQLCipher database stores a random salt where the plaintext magic
    // would be; the keyed open below is the real verification for those.
    if (allowEncrypted) return;
    throw const BackupException(
      BackupError.corrupt,
      'Database file is not a SQLite database',
    );
  }

  /// Opens a staged database for validation.
  ///
  /// Tries [encryptionKey] first (backups taken while encryption is on
  /// contain an encrypted file), then falls back to plain SQLite (backups
  /// taken before the toggle was enabled).
  AppDatabase _openStagedDatabase(File dbFile, Uint8List? encryptionKey) {
    if (encryptionKey != null) {
      try {
        return openEncryptedDatabase(dbFile, key: encryptionKey);
      } on SqliteException {
        // Not encrypted with this key — try plain SQLite below.
      }
    }
    return AppDatabase(DatabaseConnection(NativeDatabase(dbFile)));
  }

  String _snapshotStamp(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${t.year}${two(t.month)}${two(t.day)}-'
        '${two(t.hour)}${two(t.minute)}${two(t.second)}';
  }

  void _pruneSnapshots(String prefix) {
    final dir = Directory(File(prefix).parent.path);
    if (!dir.existsSync()) return;
    final base = File(prefix).uri.pathSegments.last;
    for (final entity in dir.listSync()) {
      if (entity is File && entity.uri.pathSegments.last.startsWith(base)) {
        _deleteQuietlySync(entity);
      }
    }
  }
}

void _deleteQuietlySync(FileSystemEntity entity) {
  try {
    if (entity.existsSync()) {
      entity.deleteSync(recursive: true);
    }
  } on Object {
    // Best effort.
  }
}
