import 'dart:io';

import 'package:budgetwise/app.dart';
import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/features/demo/data/demo_mode.dart';
import 'package:budgetwise/features/demo/data/demo_mode_state.dart';
import 'package:budgetwise/features/demo/domain/demo_seed.dart';
import 'package:budgetwise/features/setup/data/setup_settings.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../core/database/test_database.dart';

AppDatabase _openFileDb(File file) {
  return AppDatabase(DatabaseConnection(NativeDatabase(file)));
}

void main() {
  group('demo mode sandbox isolation (file-backed)', () {
    test('demo writes go to a separate file; the real file is untouched '
        'after exiting demo', () async {
      final dir = Directory.systemTemp.createTempSync('demo_isolation_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final realFile = File(p.join(dir.path, 'budgetwise.sqlite'));
      final demoFile = File(p.join(dir.path, 'demo.sqlite'));

      // Real database with one marker account + transaction.
      final setupDb = _openFileDb(realFile);
      final markerAccount = await setupDb.accountsDao.createAccount(
        name: 'Real Cash',
        type: AccountType.cash,
        currencyCode: 'PHP',
        openingBalanceMinor: 100000,
      );
      await setupDb.transactionsDao.createTransaction(
        type: TransactionType.expense,
        amountMinor: 5000,
        currencyCode: 'PHP',
        accountId: markerAccount,
        occurredAt: DateTime(2026, 9, 29),
      );
      await setupDb.close();

      final container = ProviderContainer(
        overrides: [
          realDatabaseOpenerProvider.overrideWithValue(
            () => _openFileDb(realFile),
          ),
          demoDatabaseOpenerProvider.overrideWithValue(
            () => _openFileDb(demoFile),
          ),
        ],
      );
      addTearDown(container.dispose);

      // Start on the real database.
      expect(container.read(demoModeActiveProvider), isFalse);
      final realNames = await container
          .read(appDatabaseProvider)
          .accountsDao
          .watchAccounts()
          .first;
      expect(realNames.map((a) => a.name), ['Real Cash']);

      // Enter demo: the demo file is created and seeded.
      await container.read(demoModeControllerProvider).enterDemo();
      expect(container.read(demoModeActiveProvider), isTrue);
      expect(demoFile.existsSync(), isTrue);

      // Write inside the sandbox.
      final demoDb = container.read(appDatabaseProvider);
      final demoCash = (await demoDb.select(demoDb.accounts).get()).singleWhere(
        (a) => a.name == DemoAccounts.cash,
      );
      await demoDb.transactionsDao.createTransaction(
        type: TransactionType.expense,
        amountMinor: 12345,
        currencyCode: 'PHP',
        accountId: demoCash.id,
        payee: 'Sandbox scribble',
        occurredAt: DateTime(2026, 9, 30),
      );

      // Exit: back on the real database.
      container.read(demoModeControllerProvider).exitDemo();
      expect(container.read(demoModeActiveProvider), isFalse);

      // The real file holds exactly the marker data — no demo rows.
      final verifyDb = _openFileDb(realFile);
      try {
        final accounts = await verifyDb.select(verifyDb.accounts).get();
        expect(accounts.map((a) => a.name), ['Real Cash']);
        final txs = await verifyDb.select(verifyDb.transactions).get();
        expect(txs.length, 1);
        expect(txs.single.amountMinor, 5000);
      } finally {
        await verifyDb.close();
      }
    });

    test('entering demo never requires the real database to exist', () async {
      final dir = Directory.systemTemp.createTempSync('demo_fresh_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final realFile = File(p.join(dir.path, 'budgetwise.sqlite'));
      final demoFile = File(p.join(dir.path, 'demo.sqlite'));

      var realOpened = false;
      final container = ProviderContainer(
        overrides: [
          realDatabaseOpenerProvider.overrideWithValue(() {
            realOpened = true;
            return _openFileDb(realFile);
          }),
          demoDatabaseOpenerProvider.overrideWithValue(
            () => _openFileDb(demoFile),
          ),
        ],
      );
      addTearDown(container.dispose);

      // Fresh install: the real file does not exist and the real opener
      // is never consulted.
      expect(realFile.existsSync(), isFalse);
      await container.read(demoModeControllerProvider).enterDemo();

      expect(container.read(demoModeActiveProvider), isTrue);
      expect(realOpened, isFalse);
      expect(realFile.existsSync(), isFalse);
      final demoDb = container.read(appDatabaseProvider);
      expect((await demoDb.select(demoDb.accounts).get()).length, 4);
    });

    test('the demo file name differs from the production file name', () {
      expect(demoDatabaseName, isNot('budgetwise'));
      expect(demoDatabaseName, 'demo');
    });
  });

  group('demo mode UI', () {
    testWidgets('settings row enters demo; banner exits back', (tester) async {
      final realDb = openTestDatabase();
      final demoDb = openTestDatabase();
      try {
        await SetupSettings(realDb.settingsDao).setSetupComplete();
        await realDb.accountsDao.createAccount(
          name: 'Real Cash',
          type: AccountType.cash,
          currencyCode: 'PHP',
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWith(
                (ref) => ref.watch(demoModeActiveProvider) ? demoDb : realDb,
              ),
            ],
            child: const BudgetWiseApp(),
          ),
        );
        await tester.pumpAndSettle();

        // No banner in normal mode.
        expect(find.byKey(const Key('demoModeBannerMessage')), findsNothing);

        // Settings → Explore demo data.
        await tester.tap(find.byKey(const Key('settingsButton')));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const Key('settingsDemoRow')),
          300,
        );
        await tester.tap(find.byKey(const Key('settingsDemoRow')));
        await tester.pumpAndSettle(); // seeding finishes, dialog pops

        // Banner marks the sandbox.
        expect(find.byKey(const Key('demoModeBannerMessage')), findsOneWidget);

        // Back on the dashboard: demo data is live.
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.text('Food'), findsWidgets); // demo budget on dashboard

        // One tap exits back to the real database.
        await tester.tap(find.byKey(const Key('demoExitButton')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('demoModeBannerMessage')), findsNothing);
        expect(find.text('Food'), findsNothing);
      } finally {
        await tester.pumpWidget(Container());
        await tester.pump(const Duration(milliseconds: 10));
        await realDb.close();
        await demoDb.close();
      }
    });

    testWidgets('wizard demo link enters the sandbox on a fresh install', (
      tester,
    ) async {
      final realDb = openTestDatabase();
      final demoDb = openTestDatabase();
      try {
        // Setup not complete: the wizard shows.
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWith(
                (ref) => ref.watch(demoModeActiveProvider) ? demoDb : realDb,
              ),
            ],
            child: const BudgetWiseApp(),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('setupExploreDemo')), findsOneWidget);

        await tester.tap(find.byKey(const Key('setupExploreDemo')));
        await tester.pumpAndSettle();

        // Demo mode seeded the sandbox and the router left the wizard.
        expect(find.byKey(const Key('demoModeBannerMessage')), findsOneWidget);
        expect(find.byKey(const Key('setupExploreDemo')), findsNothing);
        expect(find.text('Food'), findsWidgets);
      } finally {
        await tester.pumpWidget(Container());
        await tester.pump(const Duration(milliseconds: 10));
        await realDb.close();
        await demoDb.close();
      }
    });
  });
}
