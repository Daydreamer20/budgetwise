import 'dart:io';
import 'dart:typed_data';

import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/storage/app_directories.dart';
import 'package:budgetwise/features/backup/data/backup_service.dart';
import 'package:budgetwise/features/backup/data/backup_settings.dart';
import 'package:budgetwise/features/backup/data/restore_service.dart';
import 'package:budgetwise/features/backup/domain/backup_format.dart';
import 'package:budgetwise/features/security/data/database_encryption.dart';
import 'package:budgetwise/features/security/data/database_key_store.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

/// The backup/restore services; plain providers so tests can override.
final backupServiceProvider = Provider<BackupService>((ref) {
  return const BackupService();
});

/// Restore service provider.
final restoreServiceProvider = Provider<RestoreService>((ref) {
  return const RestoreService();
});

/// Typed backup settings over the settings table.
final backupSettingsProvider = Provider<BackupSettings>((ref) {
  return BackupSettings(ref.watch(appDatabaseProvider).settingsDao);
});

/// Filesystem locations a backup/restore operates on.
class BackupPaths {
  /// Creates the paths.
  const new({required this.dbFile, required this.attachmentsDir});

  /// The live database file.
  final File dbFile;

  /// The live attachments directory (may not exist yet).
  final Directory attachmentsDir;
}

/// Resolves [BackupPaths] via path_provider; overridden in tests.
final backupPathsProvider = FutureProvider<BackupPaths>((ref) async {
  return BackupPaths(
    dbFile: await databaseFile(),
    attachmentsDir: await attachmentsDirectory(),
  );
});

/// Where a created backup goes: save to a user-chosen location or open
/// the platform share sheet. A seam so widget tests can inject a fake.
abstract class BackupFileDestination {
  /// Saves [bytes] under [filename] via the system save dialog.
  ///
  /// Returns the saved URI, or null when the user cancels.
  Future<Uri?> saveBackup(Uint8List bytes, String filename);

  /// Opens the platform share sheet with the backup file.
  Future<void> shareBackup(Uint8List bytes, String filename);
}

/// [BackupFileDestination] backed by file_picker + share_plus.
///
/// Uses the system save dialog (Storage Access Framework on Android,
/// UIDocumentPicker on iOS); no storage permission and no
/// AndroidManifest/Info.plist changes are needed.
class PlatformBackupFileDestination implements BackupFileDestination {
  /// Creates the destination.
  const new();

  @override
  Future<Uri?> saveBackup(Uint8List bytes, String filename) {
    return FilePicker.saveFile(fileName: filename, bytes: bytes);
  }

  @override
  Future<void> shareBackup(Uint8List bytes, String filename) {
    return SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, mimeType: 'application/octet-stream')],
        fileNameOverrides: [filename],
      ),
    );
  }
}

/// The active [BackupFileDestination]; overridden with a fake in tests.
final backupDestinationProvider = Provider<BackupFileDestination>((ref) {
  return const PlatformBackupFileDestination();
});

/// A backup file picked for restore.
class PickedBackupFile {
  /// Creates the picked file.
  const new({required this.name, required this.bytes});

  /// Display name.
  final String name;

  /// Raw file bytes.
  final Uint8List bytes;
}

/// Seam over the platform file picker for restore; overridden in tests.
abstract class BackupFilePicker {
  /// Opens the picker; returns null when the user cancels.
  Future<PickedBackupFile?> pickBackup();
}

/// [BackupFilePicker] backed by file_picker (no storage permission
/// needed; bytes are read through the platform content resolver).
class FilePickerBackupFilePicker implements BackupFilePicker {
  /// Creates the picker.
  const new();

  @override
  Future<PickedBackupFile?> pickBackup() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const [backupFileExtension],
    );
    if (files.isEmpty) return null;
    final file = files.first;
    final bytes = await file.readAsBytes();
    return PickedBackupFile(name: file.name, bytes: Uint8List.fromList(bytes));
  }
}

/// The active [BackupFilePicker]; overridden with a fake in tests.
final backupFilePickerProvider = Provider<BackupFilePicker>((ref) {
  return const FilePickerBackupFilePicker();
});

/// Orchestrates backup/restore flows for the UI.
///
/// Backup creation reads through the live database (via `VACUUM INTO`,
/// so the app keeps running); restore stages and validates the backup
/// first, and only then closes the live database, swaps the files, and
/// invalidates [appDatabaseProvider] so every derived provider rebuilds
/// from the restored data.
class BackupActions {
  /// Creates the actions.
  new(this._ref);

  final Ref _ref;

  /// Builds backup bytes (encrypted when [password] is non-empty).
  Future<Uint8List> createBackup({String? password}) {
    return _createBackupBytes(password: password).then((r) => r.bytes);
  }

  /// Builds backup bytes and returns the suggested filename with them.
  Future<({Uint8List bytes, String filename})> createBackupWithName({
    String? password,
  }) {
    return _createBackupBytes(password: password);
  }

  Future<({Uint8List bytes, String filename})> _createBackupBytes({
    String? password,
  }) async {
    final paths = await _ref.read(backupPathsProvider.future);
    final db = _ref.read(appDatabaseProvider);
    final service = _ref.read(backupServiceProvider);
    final now = DateTime.now();
    final bytes = await service.createBackup(
      db: db,
      attachmentsDir: paths.attachmentsDir,
      password: password,
      now: now,
    );
    final filename = service.backupFilename(
      now: now,
      encrypted: password != null && password.isNotEmpty,
    );
    return (bytes: bytes, filename: filename);
  }

  /// Saves backup [bytes] via the system save dialog.
  Future<Uri?> saveBackup(Uint8List bytes, String filename) {
    return _ref.read(backupDestinationProvider).saveBackup(bytes, filename);
  }

  /// Shares backup [bytes] via the platform share sheet.
  Future<void> shareBackup(Uint8List bytes, String filename) {
    return _ref.read(backupDestinationProvider).shareBackup(bytes, filename);
  }

  /// Picks a backup file for restore; null when the user cancels.
  Future<PickedBackupFile?> pickBackupFile() {
    return _ref.read(backupFilePickerProvider).pickBackup();
  }

  /// Validates [bytes] without touching live state and returns the
  /// manifest for the confirmation UI.
  ///
  /// Throws [BackupException] on any validation failure.
  Future<BackupManifest> inspectBackup(Uint8List bytes, String? password) {
    final service = _ref.read(restoreServiceProvider);
    final db = _ref.read(appDatabaseProvider);
    return service
        .stageRestore(
          bytes: bytes,
          password: password,
          currentSchemaVersion: db.schemaVersion,
          encryptionKey: _ref.read(databaseKeyProvider),
        )
        .then((staged) async {
          await service.disposeStaged(staged);
          return staged.manifest;
        });
  }

  /// Restores [bytes] over the live database.
  ///
  /// The backup is fully staged and validated before the live database
  /// is closed; a validation failure leaves zero partial state. On
  /// success the database provider is invalidated so the whole app
  /// rebuilds from the restored data.
  Future<RestoreReport> restoreBackup({
    required Uint8List bytes,
    required String? password,
  }) async {
    final service = _ref.read(restoreServiceProvider);
    final paths = await _ref.read(backupPathsProvider.future);
    final liveDb = _ref.read(appDatabaseProvider);
    final staged = await service.stageRestore(
      bytes: bytes,
      password: password,
      currentSchemaVersion: liveDb.schemaVersion,
      encryptionKey: _ref.read(databaseKeyProvider),
    );
    try {
      final report = await service.applyStagedRestore(
        staged: staged,
        liveDb: liveDb,
        liveDbFile: paths.dbFile,
        liveAttachmentsDir: paths.attachmentsDir,
      );
      // The restored file may differ in encryption state from the key
      // the app holds (e.g. a backup taken before the toggle was
      // enabled): probe the new file and sync the key state so the
      // reopen below uses the right mode.
      final keyStore = _ref.read(databaseKeyStoreProvider);
      final effectiveKey = await probeDatabaseEncryptionKey(
        dbFile: paths.dbFile,
        keyStore: keyStore,
      );
      _ref.read(databaseKeyProvider.notifier).state = effectiveKey;
      _ref.invalidate(appDatabaseProvider);
      return report;
    } catch (_) {
      await service.disposeStaged(staged);
      rethrow;
    }
  }
}

/// The [BackupActions] the backup UI uses.
final backupActionsProvider = Provider<BackupActions>((ref) {
  return BackupActions(ref);
});
