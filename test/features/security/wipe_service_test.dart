import 'dart:io';

import 'package:budgetwise/features/security/data/database_key_store.dart';
import 'package:budgetwise/features/security/data/pin_store.dart';
import 'package:budgetwise/features/security/data/wipe_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('WipeService', () {
    late Directory temp;
    late InMemoryPinStore pinStore;
    late InMemoryDatabaseKeyStore keyStore;

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('wipe_test');
      pinStore = InMemoryPinStore();
      keyStore = InMemoryDatabaseKeyStore();
    });

    tearDown(() async {
      if (temp.existsSync()) {
        temp.deleteSync(recursive: true);
      }
    });

    WipeService service({Future<List<File>> Function()? extraFiles}) {
      return WipeService(
        databaseFile: () async => File('${temp.path}/app.sqlite'),
        attachmentsDirectory: () async => Directory('${temp.path}/attachments'),
        pinStore: pinStore,
        keyStore: keyStore,
        closeDatabase: () async {},
        extraFiles: extraFiles,
      );
    }

    test(
      'wipeAll deletes the DB, sidecars, attachments, and the PIN',
      () async {
        final db = File('${temp.path}/app.sqlite')..writeAsStringSync('db');
        final wal = File('${temp.path}/app.sqlite-wal')
          ..writeAsStringSync('wal');
        final shm = File('${temp.path}/app.sqlite-shm')
          ..writeAsStringSync('shm');
        final journal = File('${temp.path}/app.sqlite-journal')
          ..writeAsStringSync('journal');
        final attachments = Directory('${temp.path}/attachments')..createSync();
        File('${attachments.path}/receipt.jpg').writeAsStringSync('img');

        await service().wipeAll();

        expect(db.existsSync(), isFalse);
        expect(wal.existsSync(), isFalse);
        expect(shm.existsSync(), isFalse);
        expect(journal.existsSync(), isFalse);
        expect(attachments.existsSync(), isFalse);
        expect(pinStore.deleteAllCalled, isTrue);
        expect(keyStore.deleteAllCalled, isTrue);
      },
    );

    test('wipeAll deletes extra files (demo database)', () async {
      final demo = File('${temp.path}/demo.sqlite')..writeAsStringSync('d');
      await service(extraFiles: () async => <File>[demo]).wipeAll();
      expect(demo.existsSync(), isFalse);
    });

    test('wipeAll never throws for missing files', () async {
      await service().wipeAll();
      expect(pinStore.deleteAllCalled, isTrue);
    });
  });
}
