import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/features/accounts/domain/account_balance.dart';
import 'package:budgetwise/features/backup/data/backup_crypto.dart';
import 'package:budgetwise/features/backup/data/backup_service.dart';
import 'package:budgetwise/features/backup/data/restore_service.dart';
import 'package:budgetwise/features/backup/domain/backup_format.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Opens a file-backed database (backup/restore need real files).
AppDatabase openFileDatabase(String path) {
  return AppDatabase(DatabaseConnection(NativeDatabase(File(path))));
}

/// Seeds a small multi-currency ledger; returns account ids.
Future<Map<String, String>> seedLedger(AppDatabase db) async {
  final food = await db.categoriesDao.createCategory(
    name: 'Food',
    kind: CategoryKind.expense,
  );
  final salary = await db.categoriesDao.createCategory(
    name: 'Salary',
    kind: CategoryKind.income,
  );
  final cash = await db.accountsDao.createAccount(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'USD',
    openingBalanceMinor: 100000,
    openingDate: DateTime(2026),
  );
  final bank = await db.accountsDao.createAccount(
    name: 'Bank',
    type: AccountType.bank,
    currencyCode: 'PHP',
    openingBalanceMinor: 5000000,
    openingDate: DateTime(2026),
  );
  await db.transactionsDao.createTransaction(
    type: TransactionType.expense,
    amountMinor: 25000,
    currencyCode: 'USD',
    accountId: cash,
    categoryId: food,
    occurredAt: DateTime(2026, 9, 20),
    payee: 'Grocery',
    note: 'weekly shop',
  );
  await db.transactionsDao.createTransaction(
    type: TransactionType.income,
    amountMinor: 300000,
    currencyCode: 'USD',
    accountId: cash,
    categoryId: salary,
    occurredAt: DateTime(2026, 9, 25),
    payee: 'Employer',
  );
  await db.transactionsDao.createTransaction(
    type: TransactionType.expense,
    amountMinor: 150000,
    currencyCode: 'PHP',
    accountId: bank,
    categoryId: food,
    occurredAt: DateTime(2026, 9, 21),
  );
  await db.transactionsDao.createTransaction(
    type: TransactionType.transfer,
    amountMinor: 10000,
    currencyCode: 'USD',
    accountId: cash,
    toAccountId: cash,
    occurredAt: DateTime(2026, 9, 22),
    transferFeeMinor: 100,
  );
  return {'cash': cash, 'bank': bank};
}

/// account id → (minor units, currency) derived exactly like the UI does.
Future<Map<String, (int, String)>> balancesOf(AppDatabase db) async {
  final accounts = await db.select(db.accounts).get();
  final txs = await db.select(db.transactions).get();
  return {
    for (final a in accounts)
      a.id: (
        AccountBalance.of(a, txs).minorUnits,
        AccountBalance.of(a, txs).currencyCode,
      ),
  };
}

/// Full transaction rows for byte-identity comparison.
Future<List<Map<String, Object?>>> transactionRows(AppDatabase db) async {
  final rows = await (db.select(
    db.transactions,
  )..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
  return [for (final r in rows) r.toJson()];
}

/// relative path → bytes for everything under [dir].
Map<String, List<int>> readTree(Directory dir) {
  final out = <String, List<int>>{};
  if (!dir.existsSync()) return out;
  for (final e in dir.listSync(recursive: true)) {
    if (e is File) {
      out[e.path.substring(dir.path.length + 1)] = e.readAsBytesSync();
    }
  }
  return out;
}

/// Creates sample attachments under [dir].
void seedAttachments(Directory dir) {
  Directory('${dir.path}/receipts').createSync(recursive: true);
  File('${dir.path}/receipts/r1.png')
      .writeAsBytesSync(List<int>.generate(1024, (i) => i % 256));
  File('${dir.path}/note.txt').writeAsStringSync('attachment with ünicode ✓');
}

/// Stages [bytes] expecting [error]; asserts the live DB is untouched.
Future<void> expectStageFails({
  required Uint8List bytes,
  required String? password,
  required int currentSchemaVersion,
  required BackupError error,
  required AppDatabase liveDb,
  required Map<String, (int, String)> balancesBefore,
  required Directory liveDir,
}) async {
  const service = RestoreService();
  await expectLater(
    service.stageRestore(
      bytes: bytes,
      password: password,
      currentSchemaVersion: currentSchemaVersion,
    ),
    throwsA(isA<BackupException>().having((e) => e.error, 'error', error)),
  );
  // No partial state: the live DB still opens with identical balances,
  // and no safety snapshot was taken.
  expect(await balancesOf(liveDb), equals(balancesBefore));
  expect(
    liveDir.listSync().whereType<File>().any(
      (f) => f.path.contains('.pre-restore.'),
    ),
    isFalse,
  );
}

/// Rewrites the manifest inside an unencrypted backup and re-zips it.
Uint8List rezipWithManifest(
  Uint8List backupBytes,
  Map<String, Object?> Function(Map<String, Object?>) mutate,
) {
  final archive = ZipDecoder().decodeBytes(backupBytes);
  final out = Archive();
  for (final file in archive.files) {
    if (file.name == backupManifestEntry) {
      final manifest = jsonDecode(
        utf8.decode(file.content as List<int>),
      ) as Map<String, Object?>;
      final rewritten = utf8.encode(jsonEncode(mutate(manifest)));
      out.addFile(ArchiveFile(file.name, rewritten.length, rewritten));
    } else {
      out.addFile(file);
    }
  }
  return Uint8List.fromList(ZipEncoder().encode(out));
}

void main() {
  late Directory deviceDir; // the "device" being backed up
  late Directory freshDir; // the "fresh install" being restored into
  late AppDatabase deviceDb;
  late Map<String, (int, String)> deviceBalances;
  late List<Map<String, Object?>> deviceTxRows;
  late Map<String, List<int>> deviceAttachments;

  setUp(() async {
    deviceDir = await Directory.systemTemp.createTemp('bw-device-');
    freshDir = await Directory.systemTemp.createTemp('bw-fresh-');
    deviceDb = openFileDatabase('${deviceDir.path}/budgetwise.sqlite');
    await seedLedger(deviceDb);
    deviceBalances = await balancesOf(deviceDb);
    deviceTxRows = await transactionRows(deviceDb);
    final attachments = Directory('${deviceDir.path}/attachments');
    seedAttachments(attachments);
    deviceAttachments = readTree(attachments);
  });

  tearDown(() async {
    await deviceDb.close();
    await deviceDir.delete(recursive: true);
    await freshDir.delete(recursive: true);
  });

  /// Applies [backupBytes] to a fresh live DB in [freshDir] and reopens it.
  Future<AppDatabase> restoreIntoFresh(
    Uint8List backupBytes, {
    String? password,
  }) async {
    const service = RestoreService();
    final liveDb = openFileDatabase('${freshDir.path}/budgetwise.sqlite');
    final staged = await service.stageRestore(
      bytes: backupBytes,
      password: password,
      currentSchemaVersion: liveDb.schemaVersion,
    );
    expect(staged.manifest.schemaVersion <= liveDb.schemaVersion, isTrue);
    await service.applyStagedRestore(
      staged: staged,
      liveDb: liveDb,
      liveDbFile: File('${freshDir.path}/budgetwise.sqlite'),
      liveAttachmentsDir: Directory('${freshDir.path}/attachments'),
    );
    // applyStagedRestore closed liveDb; reopen to verify.
    return openFileDatabase('${freshDir.path}/budgetwise.sqlite');
  }

  group('backup/restore roundtrip', () {
    test('unencrypted: balances byte-identical, attachments intact', () async {
      const backupService = BackupService();
      final bytes = await backupService.createBackup(
        db: deviceDb,
        attachmentsDir: Directory('${deviceDir.path}/attachments'),
      );
      expect(isEncryptedBackup(bytes), isFalse);

      final restored = await restoreIntoFresh(bytes);
      try {
        expect(await balancesOf(restored), equals(deviceBalances));
        expect(await transactionRows(restored), equals(deviceTxRows));
        expect(
          readTree(Directory('${freshDir.path}/attachments')),
          equals(deviceAttachments),
        );
      } finally {
        await restored.close();
      }
    });

    test('encrypted: roundtrip with password', () async {
      const backupService = BackupService();
      final bytes = await backupService.createBackup(
        db: deviceDb,
        attachmentsDir: Directory('${deviceDir.path}/attachments'),
        password: 's3cr3t-päss',
      );
      expect(isEncryptedBackup(bytes), isTrue);

      final restored = await restoreIntoFresh(bytes, password: 's3cr3t-päss');
      try {
        expect(await balancesOf(restored), equals(deviceBalances));
        expect(await transactionRows(restored), equals(deviceTxRows));
        expect(
          readTree(Directory('${freshDir.path}/attachments')),
          equals(deviceAttachments),
        );
      } finally {
        await restored.close();
      }
    });

    test('backup with no attachments restores cleanly', () async {
      const backupService = BackupService();
      final bytes = await backupService.createBackup(
        db: deviceDb,
        attachmentsDir: Directory('${deviceDir.path}/nope-missing'),
      );
      final restored = await restoreIntoFresh(bytes);
      try {
        expect(await balancesOf(restored), equals(deviceBalances));
        expect(Directory('${freshDir.path}/attachments').existsSync(), isFalse);
      } finally {
        await restored.close();
      }
    });

    test(
      'restore with no attachments in backup clears live attachments',
      () async {
        const backupService = BackupService();
        final bytes = await backupService.createBackup(
          db: deviceDb,
          attachmentsDir: Directory('${deviceDir.path}/nope-missing'),
        );
        // The "fresh install" already has stray attachments.
        seedAttachments(Directory('${freshDir.path}/attachments'));

        final restored = await restoreIntoFresh(bytes);
        try {
          expect(await balancesOf(restored), equals(deviceBalances));
          expect(
            Directory('${freshDir.path}/attachments').existsSync(),
            isFalse,
            reason: 'restored state must match the backup exactly',
          );
        } finally {
          await restored.close();
        }
      },
    );
  });

  group('restore failure modes leave zero partial state', () {
    test('wrong password', () async {
      const backupService = BackupService();
      final bytes = await backupService.createBackup(
        db: deviceDb,
        attachmentsDir: Directory('${deviceDir.path}/attachments'),
        password: 'right-password',
      );
      final liveDb = openFileDatabase('${freshDir.path}/budgetwise.sqlite');
      try {
        await expectStageFails(
          bytes: bytes,
          password: 'wrong-password',
          currentSchemaVersion: liveDb.schemaVersion,
          error: BackupError.wrongPasswordOrCorrupt,
          liveDb: liveDb,
          balancesBefore: await balancesOf(liveDb),
          liveDir: freshDir,
        );
      } finally {
        await liveDb.close();
      }
    });

    test('encrypted backup without password', () async {
      const backupService = BackupService();
      final bytes = await backupService.createBackup(
        db: deviceDb,
        attachmentsDir: Directory('${deviceDir.path}/attachments'),
        password: 'right-password',
      );
      final liveDb = openFileDatabase('${freshDir.path}/budgetwise.sqlite');
      try {
        await expectStageFails(
          bytes: bytes,
          password: null,
          currentSchemaVersion: liveDb.schemaVersion,
          error: BackupError.needsPassword,
          liveDb: liveDb,
          balancesBefore: await balancesOf(liveDb),
          liveDir: freshDir,
        );
      } finally {
        await liveDb.close();
      }
    });

    test('corrupted zip (flipped byte)', () async {
      const backupService = BackupService();
      final bytes = await backupService.createBackup(
        db: deviceDb,
        attachmentsDir: Directory('${deviceDir.path}/attachments'),
      );
      final corrupted = Uint8List.fromList(bytes);
      corrupted[corrupted.length ~/ 2] ^= 0xFF;
      final liveDb = openFileDatabase('${freshDir.path}/budgetwise.sqlite');
      try {
        await expectStageFails(
          bytes: corrupted,
          password: null,
          currentSchemaVersion: liveDb.schemaVersion,
          error: BackupError.corrupt,
          liveDb: liveDb,
          balancesBefore: await balancesOf(liveDb),
          liveDir: freshDir,
        );
      } finally {
        await liveDb.close();
      }
    });

    test('truncated file', () async {
      const backupService = BackupService();
      final bytes = await backupService.createBackup(
        db: deviceDb,
        attachmentsDir: Directory('${deviceDir.path}/attachments'),
      );
      final liveDb = openFileDatabase('${freshDir.path}/budgetwise.sqlite');
      try {
        await expectStageFails(
          bytes: bytes.sublist(0, bytes.length ~/ 3),
          password: null,
          currentSchemaVersion: liveDb.schemaVersion,
          error: BackupError.corrupt,
          liveDb: liveDb,
          balancesBefore: await balancesOf(liveDb),
          liveDir: freshDir,
        );
      } finally {
        await liveDb.close();
      }
    });

    test('not a backup at all', () async {
      final liveDb = openFileDatabase('${freshDir.path}/budgetwise.sqlite');
      try {
        await expectStageFails(
          bytes: Uint8List.fromList(utf8.encode('definitely not a backup')),
          password: null,
          currentSchemaVersion: liveDb.schemaVersion,
          error: BackupError.notABackup,
          liveDb: liveDb,
          balancesBefore: await balancesOf(liveDb),
          liveDir: freshDir,
        );
      } finally {
        await liveDb.close();
      }
    });

    test('zip-slip entry is rejected', () async {
      final evil = Archive()
        ..addFile(ArchiveFile(backupManifestEntry, 2, utf8.encode('{}')))
        ..addFile(ArchiveFile('../evil.txt', 3, [1, 2, 3]));
      final bytes = Uint8List.fromList(ZipEncoder().encode(evil));
      final liveDb = openFileDatabase('${freshDir.path}/budgetwise.sqlite');
      try {
        await expectStageFails(
          bytes: bytes,
          password: null,
          currentSchemaVersion: liveDb.schemaVersion,
          error: BackupError.corrupt,
          liveDb: liveDb,
          balancesBefore: await balancesOf(liveDb),
          liveDir: freshDir,
        );
      } finally {
        await liveDb.close();
      }
    });

    test('newer schema is refused', () async {
      const backupService = BackupService();
      final bytes = await backupService.createBackup(
        db: deviceDb,
        attachmentsDir: Directory('${deviceDir.path}/attachments'),
      );
      final newer = rezipWithManifest(
        bytes,
        (m) => {...m, 'schemaVersion': 999},
      );
      final liveDb = openFileDatabase('${freshDir.path}/budgetwise.sqlite');
      try {
        await expectStageFails(
          bytes: newer,
          password: null,
          currentSchemaVersion: liveDb.schemaVersion,
          error: BackupError.newerSchema,
          liveDb: liveDb,
          balancesBefore: await balancesOf(liveDb),
          liveDir: freshDir,
        );
      } finally {
        await liveDb.close();
      }
    });
  });

  group('schema compatibility', () {
    test('older schema restores through the normal migration path', () async {
      const backupService = BackupService();
      final bytes = await backupService.createBackup(
        db: deviceDb,
        attachmentsDir: Directory('${deviceDir.path}/attachments'),
      );
      // Pretend the backup came from an older app; the staged DB still
      // opens through AppDatabase's onUpgrade migration path.
      final older = rezipWithManifest(bytes, (m) => {...m, 'schemaVersion': 7});
      final restored = await restoreIntoFresh(older);
      try {
        expect(await balancesOf(restored), equals(deviceBalances));
      } finally {
        await restored.close();
      }
    });
  });

  group('safety snapshot', () {
    test('pre-restore snapshot holds the pre-restore balances', () async {
      const backupService = BackupService();
      const service = RestoreService();
      final bytes = await backupService.createBackup(
        db: deviceDb,
        attachmentsDir: Directory('${deviceDir.path}/attachments'),
      );

      // The live DB diverges from the backup before restoring.
      final liveDb = openFileDatabase('${freshDir.path}/budgetwise.sqlite');
      final liveCash = await liveDb.accountsDao.createAccount(
        name: 'Live cash',
        type: AccountType.cash,
        currencyCode: 'USD',
        openingBalanceMinor: 100,
        openingDate: DateTime(2026),
      );
      await liveDb.transactionsDao.createTransaction(
        type: TransactionType.expense,
        amountMinor: 40,
        currencyCode: 'USD',
        accountId: liveCash,
        occurredAt: DateTime(2026, 9, 20),
      );
      final liveBalancesBefore = await balancesOf(liveDb);

      final staged = await service.stageRestore(
        bytes: bytes,
        password: null,
        currentSchemaVersion: liveDb.schemaVersion,
      );
      final report = await service.applyStagedRestore(
        staged: staged,
        liveDb: liveDb,
        liveDbFile: File('${freshDir.path}/budgetwise.sqlite'),
        liveAttachmentsDir: Directory('${freshDir.path}/attachments'),
      );

      // The live path now holds the backup's data...
      final restored = openFileDatabase('${freshDir.path}/budgetwise.sqlite');
      try {
        expect(await balancesOf(restored), equals(deviceBalances));
      } finally {
        await restored.close();
      }

      // ...and the safety snapshot holds the pre-restore data.
      final snapshot = openFileDatabase(report.safetySnapshotPath);
      try {
        expect(await balancesOf(snapshot), equals(liveBalancesBefore));
      } finally {
        await snapshot.close();
      }
    });
  });
}
