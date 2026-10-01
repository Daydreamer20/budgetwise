import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/setup/data/setup_settings.dart';
import 'package:budgetwise/features/setup/presentation/setup_wizard_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// Pumps [SetupWizardScreen] on a fresh in-memory database.
Future<AppDatabase> _pumpWizard(WidgetTester tester) async {
  final db = openTestDatabase();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SetupWizardScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return db;
}

/// Releases the database after the test body (unmount first so drift's
/// stream teardown can't hang fake-async cleanup).
Future<void> _closeDatabase(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

/// Advances the wizard from the currency step to the account step,
/// optionally switching the currency to [currencyCode] first.
Future<void> _reachAccountStep(
  WidgetTester tester, {
  String? currencyCode,
}) async {
  if (currencyCode != null) {
    await tester.enterText(
      find.byKey(const Key('setupCurrencySearch')),
      currencyCode == 'PHP' ? 'peso' : currencyCode,
    );
    await tester.pump();
    await tester.pump();
    await tester.scrollUntilVisible(
      find.byKey(Key('setupCurrency-$currencyCode')),
      200,
      scrollable: find.descendant(
        of: find.byKey(const Key('setupCurrencyList')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(find.byKey(Key('setupCurrency-$currencyCode')));
    await tester.pump();
  }
  await tester.tap(find.byKey(const Key('setupContinue')));
  await tester.pumpAndSettle();
  // Month-start-day step: keep the default.
  await tester.tap(find.byKey(const Key('setupContinue')));
  await tester.pumpAndSettle();
  expect(find.byKey(const Key('setupAccountNameField')), findsOneWidget);
}

/// Taps "Get started" and waits until the setup flag is persisted.
Future<void> _finishWizard(WidgetTester tester, AppDatabase db) async {
  await tester.tap(find.byKey(const Key('setupGetStarted')));
  for (var i = 0; i < 100; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (await SetupSettings(db.settingsDao).isSetupComplete()) break;
  }
  expect(
    await SetupSettings(db.settingsDao).isSetupComplete(),
    isTrue,
    reason: 'setup flag should be persisted after finishing the wizard',
  );
}

void main() {
  group('SetupWizardScreen', () {
    testWidgets('full happy path persists settings, account and pack', (
      tester,
    ) async {
      final db = await _pumpWizard(tester);
      try {
        expect(find.text('Step 1 of 4'), findsOneWidget);

        // Step 1: currency — search and pick PHP.
        await tester.enterText(
          find.byKey(const Key('setupCurrencySearch')),
          'peso',
        );
        await tester.pump();
        await tester.pump();
        await tester.scrollUntilVisible(
          find.byKey(const Key('setupCurrency-PHP')),
          200,
          scrollable: find.descendant(
            of: find.byKey(const Key('setupCurrencyList')),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.tap(find.byKey(const Key('setupCurrency-PHP')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('setupContinue')));
        await tester.pumpAndSettle();
        expect(find.text('Step 2 of 4'), findsOneWidget);

        // Step 2: month-start day — bump to 3.
        await tester.tap(find.byKey(const Key('setupMonthDayPlus')));
        await tester.tap(find.byKey(const Key('setupMonthDayPlus')));
        await tester.pump();
        expect(find.text('Months start on day 3.'), findsOneWidget);
        await tester.tap(find.byKey(const Key('setupContinue')));
        await tester.pumpAndSettle();
        expect(find.text('Step 3 of 4'), findsOneWidget);

        // Step 3: first account.
        await tester.enterText(
          find.byKey(const Key('setupAccountNameField')),
          'Wallet',
        );
        await tester.enterText(
          find.byKey(const Key('setupAccountBalanceField')),
          '100.50',
        );
        await tester.pump();
        await tester.pump();
        await tester.tap(find.byKey(const Key('setupContinue')));
        await tester.pumpAndSettle();
        expect(find.text('Step 4 of 4'), findsOneWidget);

        // Step 4: keep the standard pack and finish.
        await _finishWizard(tester, db);

        final setup = SetupSettings(db.settingsDao);
        expect(await setup.defaultCurrency(), 'PHP');
        expect(await setup.monthStartDay(), 3);

        final accounts = await db.select(db.accounts).get();
        expect(accounts, hasLength(1));
        expect(accounts.single.name, 'Wallet');
        expect(accounts.single.currencyCode, 'PHP');
        expect(accounts.single.openingBalanceMinor, 10050);

        final categories = await db.select(db.categories).get();
        expect(categories, hasLength(44));
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('empty pack choice seeds no categories', (tester) async {
      final db = await _pumpWizard(tester);
      try {
        await _reachAccountStep(tester);
        await tester.enterText(
          find.byKey(const Key('setupAccountNameField')),
          'Wallet',
        );
        await tester.pump();
        await tester.pump();
        await tester.tap(find.byKey(const Key('setupContinue')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('setupPackEmpty')));
        await tester.pump();
        await _finishWizard(tester, db);

        final categories = await db.select(db.categories).get();
        expect(categories, isEmpty);

        final accounts = await db.select(db.accounts).get();
        expect(accounts, hasLength(1));
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('account name is required before continuing', (tester) async {
      final db = await _pumpWizard(tester);
      try {
        await _reachAccountStep(tester);
        await tester.tap(find.byKey(const Key('setupContinue')));
        await tester.pump();

        // Still on the account step with a validation error.
        expect(find.text('Step 3 of 4'), findsOneWidget);
        expect(find.text('Please enter a name'), findsOneWidget);
        expect(await SetupSettings(db.settingsDao).isSetupComplete(), isFalse);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('invalid opening balance is rejected', (tester) async {
      final db = await _pumpWizard(tester);
      try {
        await _reachAccountStep(tester);
        await tester.enterText(
          find.byKey(const Key('setupAccountNameField')),
          'Wallet',
        );
        await tester.enterText(
          find.byKey(const Key('setupAccountBalanceField')),
          'abc',
        );
        await tester.pump();
        await tester.pump();
        await tester.tap(find.byKey(const Key('setupContinue')));
        await tester.pump();

        expect(find.text('Step 3 of 4'), findsOneWidget);
        expect(find.text('Enter a valid amount'), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('back button returns to the previous step', (tester) async {
      final db = await _pumpWizard(tester);
      try {
        await tester.tap(find.byKey(const Key('setupContinue')));
        await tester.pumpAndSettle();
        expect(find.text('Step 2 of 4'), findsOneWidget);

        await tester.tap(find.byKey(const Key('setupBack')));
        await tester.pumpAndSettle();
        expect(find.text('Step 1 of 4'), findsOneWidget);
        expect(find.byKey(const Key('setupCurrencySearch')), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });
  });
}
