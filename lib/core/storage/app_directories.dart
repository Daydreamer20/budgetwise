import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// The SQLite file name drift_flutter uses for `driftDatabase(name: ...)`.
///
/// drift_flutter resolves the file as
/// `<application-documents>/budgetwise.sqlite` (see its `native.dart`);
/// this helper computes the same path so the backup feature can snapshot
/// the live file without reaching into drift internals.
Future<File> databaseFile() async {
  final docs = await getApplicationDocumentsDirectory();
  return File(p.join(docs.path, 'budgetwise.sqlite'));
}

/// Journal sidecar files belonging to [dbFile], if they exist.
List<File> databaseSidecars(File dbFile) {
  return <File>[
    File('${dbFile.path}-wal'),
    File('${dbFile.path}-shm'),
  ].where((f) => f.existsSync()).toList();
}

/// The directory user attachments (receipt photos, etc.) live in.
///
/// Created lazily by whoever first writes an attachment; readers must
/// tolerate it not existing yet.
Future<Directory> attachmentsDirectory() async {
  final docs = await getApplicationDocumentsDirectory();
  return Directory(p.join(docs.path, 'attachments'));
}

/// The default automatic-backup folder: `<docs>/backups`.
///
/// Used when the user has not chosen a folder. It lives inside the app
/// sandbox, so it is always writable without storage permissions — a
/// user-chosen folder outside the sandbox may lose writability, which the
/// auto-backup engine treats as a revocation (see `AutoBackupEngine`).
Future<Directory> defaultAutoBackupDirectory() async {
  final docs = await getApplicationDocumentsDirectory();
  return Directory(p.join(docs.path, 'backups'));
}
