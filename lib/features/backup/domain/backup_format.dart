import 'dart:convert';
import 'dart:typed_data';

/// On-disk backup format (`.bwbackup`).
///
/// An unencrypted backup is a plain ZIP archive. An encrypted backup is
/// the ZIP wrapped in the envelope produced by `backup_crypto.dart`:
///
/// ```text
/// magic (4 bytes: 0x42 0x57 0x42 0x4B "BWBK")
/// format version (1 byte, currently 1)
/// salt (16 bytes, PBKDF2)
/// AES-GCM concatenation (12-byte nonce | ciphertext | 16-byte tag)
/// ```
///
/// The ZIP itself always contains:
/// * `budgetwise-backup.json` — the [BackupManifest] below.
/// * `db.sqlite` — a `VACUUM INTO` snapshot of the Drift database.
/// * `attachments/<relative-path>` — user attachments, when present.
///
/// Entry names are validated on restore: anything outside these roots or
/// containing `..` is rejected as corrupt (zip-slip protection).

/// File extension for BudgetWise backups.
const backupFileExtension = 'bwbackup';

/// Magic bytes identifying an encrypted backup envelope.
const List<int> backupMagic = [0x42, 0x57, 0x42, 0x4B]; // "BWBK"

/// Current envelope format version.
const int backupFormatVersion = 1;

/// PBKDF2 salt length in bytes.
const int backupSaltLength = 16;

/// Manifest entry name inside the backup ZIP.
const String backupManifestEntry = 'budgetwise-backup.json';

/// Database snapshot entry name inside the backup ZIP.
const String backupDatabaseEntry = 'db.sqlite';

/// Attachment entry prefix inside the backup ZIP.
const String backupAttachmentsPrefix = 'attachments/';

/// Describes a backup; stored as JSON in the archive and used for
/// pre-restore validation.
class BackupManifest {
  /// Creates a manifest.
  const new({
    required this.formatVersion,
    required this.schemaVersion,
    required this.appVersion,
    required this.createdAt,
    required this.encrypted,
  });

  /// Parses the JSON stored in the ZIP; throws [BackupException] with
  /// [BackupError.corrupt] when the shape is wrong.
  factory fromJson(Map<String, Object?> json) {
    final formatVersion = json['formatVersion'];
    final schemaVersion = json['schemaVersion'];
    final appVersion = json['appVersion'];
    final createdAt = json['createdAt'];
    final encrypted = json['encrypted'];
    if (formatVersion is! int ||
        schemaVersion is! int ||
        appVersion is! String ||
        createdAt is! String ||
        encrypted is! bool) {
      throw const BackupException(BackupError.corrupt);
    }
    final parsed = DateTime.tryParse(createdAt);
    if (parsed == null) {
      throw const BackupException(BackupError.corrupt);
    }
    return BackupManifest(
      formatVersion: formatVersion,
      schemaVersion: schemaVersion,
      appVersion: appVersion,
      createdAt: parsed.toUtc(),
      encrypted: encrypted,
    );
  }

  /// Parses raw manifest bytes; throws [BackupException] on any failure.
  factory fromBytes(Uint8List bytes) {
    try {
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map<String, Object?>) {
        throw const BackupException(BackupError.corrupt);
      }
      return BackupManifest.fromJson(decoded);
    } on BackupException {
      rethrow;
    } on Object {
      throw const BackupException(BackupError.corrupt);
    }
  }

  /// Envelope format version (1).
  final int formatVersion;

  /// The Drift schema version the database snapshot was taken from.
  final int schemaVersion;

  /// The app version that produced the backup (informational).
  final String appVersion;

  /// When the backup was created (UTC, ISO-8601).
  final DateTime createdAt;

  /// Whether the archive is AES-encrypted.
  final bool encrypted;

  /// Serializes to the JSON stored in the ZIP.
  Map<String, Object?> toJson() => {
    'formatVersion': formatVersion,
    'schemaVersion': schemaVersion,
    'appVersion': appVersion,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'encrypted': encrypted,
  };
}

/// Machine-readable backup/restore failure reasons; the UI maps each to a
/// localized message.
enum BackupError {
  /// The file is neither an encrypted envelope nor a ZIP backup.
  notABackup,

  /// The backup is encrypted but no password was supplied.
  needsPassword,

  /// AES-GCM authentication failed: wrong password, or the file was
  /// modified/corrupted. These are cryptographically indistinguishable.
  wrongPasswordOrCorrupt,

  /// The archive is damaged (bad ZIP, missing manifest, unreadable DB).
  corrupt,

  /// The backup's schema version is newer than this app's; refusing
  /// rather than risking an unknown schema.
  newerSchema,

  /// A filesystem error (read/write/space) outside the backup format.
  ioError,
}

/// Thrown by the backup/restore services; carries a machine-readable
/// [error] the UI turns into a localized message.
class BackupException implements Exception {
  /// Creates the exception.
  const new(this.error, [this.detail]);

  /// What went wrong.
  final BackupError error;

  /// Optional human-readable detail (never a secret).
  final String? detail;

  @override
  String toString() =>
      'BackupException($error${detail == null ? '' : ', $detail'})';
}
