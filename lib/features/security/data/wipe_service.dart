import 'dart:io';

import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/storage/app_directories.dart';
import 'package:budgetwise/features/security/data/database_key_store.dart';
import 'package:budgetwise/features/security/data/pin_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Erases all app data for the "forgot PIN" escape hatch.
///
/// There is no PIN recovery by design (the PIN is only a salted hash in
/// secure storage — nothing to recover it from), so forgetting the PIN
/// means starting over: the database file (+ WAL/SHM/journal sidecars),
/// the attachments directory, and everything in secure storage (the PIN
/// hash and the SQLCipher database key) are deleted. The caller then
/// resets the in-memory state and navigates to the setup wizard.
class WipeService {
  /// Creates the service.
  ///
  /// [databaseFile] and [attachmentsDirectory] are injectable resolvers
  /// so tests can point at a temp directory; [closeDatabase] closes the
  /// live database before its file is deleted; [extraFiles] covers
  /// additional files (the demo-mode database).
  new({
    required this.databaseFile,
    required this.attachmentsDirectory,
    required this.pinStore,
    required this.keyStore,
    required this.closeDatabase,
    this.extraFiles,
  });

  /// Resolves the live database file.
  final Future<File> Function() databaseFile;

  /// Resolves the attachments directory.
  final Future<Directory> Function() attachmentsDirectory;

  /// The PIN store whose contents are wiped.
  final PinStore pinStore;

  /// The database-key store whose contents are wiped.
  final DatabaseKeyStore keyStore;

  /// Closes the live database before its file is deleted.
  final Future<void> Function() closeDatabase;

  /// Extra files to delete (the demo-mode database).
  final Future<List<File>> Function()? extraFiles;

  /// Deletes all app data. Never throws for missing files — every
  /// delete is existence-checked first.
  Future<void> wipeAll() async {
    await closeDatabase();
    final dbFile = await databaseFile();
    final targets = <File>[
      dbFile,
      File('${dbFile.path}-wal'),
      File('${dbFile.path}-shm'),
      File('${dbFile.path}-journal'),
      ...?await extraFiles?.call(),
    ];
    for (final file in targets) {
      if (file.existsSync()) {
        file.deleteSync();
      }
    }
    final attachments = await attachmentsDirectory();
    if (attachments.existsSync()) {
      attachments.deleteSync(recursive: true);
    }
    await pinStore.deleteAll();
    await keyStore.deleteAll();
  }
}

/// The app's [WipeService], wired to the real app directories.
final Provider<WipeService> wipeServiceProvider = Provider<WipeService>((ref) {
  return WipeService(
    databaseFile: databaseFile,
    attachmentsDirectory: attachmentsDirectory,
    pinStore: ref.watch(pinStoreProvider),
    keyStore: ref.watch(databaseKeyStoreProvider),
    closeDatabase: () => ref.read(appDatabaseProvider).close(),
    extraFiles: () async {
      // The demo-mode sandbox database (see demo_mode_state.dart).
      final docs = await getApplicationDocumentsDirectory();
      final demo = File(p.join(docs.path, 'demo.sqlite'));
      return <File>[demo, File('${demo.path}-wal'), File('${demo.path}-shm')];
    },
  );
});
