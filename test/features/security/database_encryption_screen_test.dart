import 'dart:io';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/security/data/app_lock.dart';
import 'package:budgetwise/features/security/data/biometric_auth.dart';
import 'package:budgetwise/features/security/data/database_encryption.dart';
import 'package:budgetwise/features/security/data/database_key_store.dart';
import 'package:budgetwise/features/security/data/pin_store.dart';
import 'package:budgetwise/features/security/presentation/security_settings_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// An [AppLock] that starts unlocked and initialized.
class _UnlockedAppLock extends AppLock {
  @override
  AppLockState build() {
    return const AppLockState(locked: false, initialized: true);
  }
}

Uint8List testKey() =>
    Uint8List.fromList(List<int>.generate(databaseKeyLength, (i) => i));

void main() {
  group('SecuritySettingsScreen database encryption toggle', () {
    late Directory dir;
    late File dbFile;
    late InMemoryDatabaseKeyStore keyStore;
    late ProviderContainer container;

    Future<void> pumpScreen(WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(openTestDatabase()),
            realDatabaseOpenerProvider.overrideWith((ref) {
              final key = ref.watch(databaseKeyProvider);
              if (key == null) {
                return () =>
                    AppDatabase(DatabaseConnection(NativeDatabase(dbFile)));
              }
              return () => openEncryptedDatabase(dbFile, key: key);
            }),
            databaseFileProvider.overrideWithValue(dbFile),
            databaseKeyStoreProvider.overrideWithValue(keyStore),
            pinStoreProvider.overrideWithValue(InMemoryPinStore()),
            biometricAuthProvider.overrideWithValue(FakeBiometricAuth()),
            appLockProvider.overrideWith(_UnlockedAppLock.new),
          ],
          child: Builder(
            builder: (context) {
              container = ProviderScope.containerOf(context);
              return const MaterialApp(
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: SecuritySettingsScreen(),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('db-encryption-ui');
      dbFile = File('${dir.path}/budgetwise.sqlite');
      // Seed a real file database the toggle will migrate.
      final seed = AppDatabase(DatabaseConnection(NativeDatabase(dbFile)));
      await seed.settingsDao.setValue('ui.k', '"ui-v"');
      await seed.close();
      keyStore = InMemoryDatabaseKeyStore();
    });

    tearDown(() async {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });

    testWidgets('toggle starts off and cancel leaves it off', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      try {
        await pumpScreen(tester);

        final tile = tester.widget<SwitchListTile>(
          find.byKey(const Key('securityDatabaseEncryptionSwitch')),
        );
        expect(tile.value, isFalse);

        await tester.tap(
          find.byKey(const Key('securityDatabaseEncryptionSwitch')),
        );
        await tester.pumpAndSettle();
        // Confirm dialog appears.
        expect(find.text('Encrypt database?'), findsOneWidget);

        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        expect(
          tester
              .widget<SwitchListTile>(
                find.byKey(const Key('securityDatabaseEncryptionSwitch')),
              )
              .value,
          isFalse,
        );
        expect(await keyStore.readKey(), isNull);
      } finally {
        await tester.pumpWidget(Container());
        await tester.pump(const Duration(milliseconds: 10));
      }
    });

    testWidgets('confirming encrypts: tile flips on and key is stored', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      try {
        await pumpScreen(tester);

        await tester.tap(
          find.byKey(const Key('securityDatabaseEncryptionSwitch')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Encrypt'));
        // The migration runs with sync file IO; pump until the tile flips.
        await tester.pumpAndSettle();

        expect(
          tester
              .widget<SwitchListTile>(
                find.byKey(const Key('securityDatabaseEncryptionSwitch')),
              )
              .value,
          isTrue,
        );
        expect(await keyStore.readKey(), isNotNull);
        expect(find.text('Database encryption enabled'), findsOneWidget);
      } finally {
        await tester.pumpWidget(Container());
        await tester.pump(const Duration(milliseconds: 10));
      }
    });

    testWidgets('toggling off decrypts again', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      try {
        // Pre-encrypt the file and seed the provider state.
        final key = testKey();
        await migrateDatabaseFile(dbFile: dbFile, key: key, encrypt: true);
        final preStore = InMemoryDatabaseKeyStore();
        await preStore.writeKey(key);
        keyStore = preStore;

        await pumpScreen(tester);
        container.read(databaseKeyProvider.notifier).state = key;
        await tester.pumpAndSettle();

        expect(
          tester
              .widget<SwitchListTile>(
                find.byKey(const Key('securityDatabaseEncryptionSwitch')),
              )
              .value,
          isTrue,
        );

        await tester.tap(
          find.byKey(const Key('securityDatabaseEncryptionSwitch')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Remove encryption?'), findsOneWidget);
        await tester.tap(find.text('Remove encryption'));
        await tester.pumpAndSettle();

        expect(
          tester
              .widget<SwitchListTile>(
                find.byKey(const Key('securityDatabaseEncryptionSwitch')),
              )
              .value,
          isFalse,
        );
        expect(await keyStore.readKey(), isNull);
        expect(find.text('Database encryption removed'), findsOneWidget);
      } finally {
        await tester.pumpWidget(Container());
        await tester.pump(const Duration(milliseconds: 10));
      }
    });
  });
}
