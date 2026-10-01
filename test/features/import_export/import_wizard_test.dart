import 'dart:io';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/features/import_export/data/import_file_source.dart';
import 'package:budgetwise/features/import_export/data/import_wizard_providers.dart';
import 'package:budgetwise/features/import_export/presentation/import_wizard_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// Fake file source returning the bank_a fixture instead of opening the
/// system picker.
class _FakeFileSource implements ImportFileSource {
  @override
  Future<PickedImportFile?> pickCsv() async => PickedImportFile(
    name: 'bank_a.csv',
    bytes: File('test/fixtures/import/bank_a.csv').readAsBytesSync(),
  );
}

Future<(AppDatabase, String)> _pumpWizard(WidgetTester tester) async {
  final db = openTestDatabase();
  final accountId = await db.accountsDao.createAccount(
    name: 'Checking',
    type: AccountType.cash,
    currencyCode: 'USD',
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        importFileSourceProvider.overrideWithValue(_FakeFileSource()),
      ],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ImportWizardScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (db, accountId);
}

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(ImportWizardScreen)));

Future<void> _tapContinue(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
  await tester.pumpAndSettle();
}

/// Releases the database after the test body (unmount first so drift's
/// stream teardown can't hang fake-async cleanup).
Future<void> _closeDatabase(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

void main() {
  group('ImportWizardScreen', () {
    testWidgets('full happy path imports the fixture', (tester) async {
      final (db, accountId) = await _pumpWizard(tester);
      final container = _container(tester);

      // Step 1: pick the file.
      await tester.tap(find.text('Choose CSV file'));
      await tester.pumpAndSettle();
      expect(find.textContaining('bank_a.csv'), findsWidgets);
      expect(container.read(importWizardProvider).fileName, 'bank_a.csv');

      // Step 2: mapping. Continue is disabled until a target account
      // is chosen.
      await _tapContinue(tester);
      var state = container.read(importWizardProvider);
      expect(state.step, ImportWizardStep.mapping);
      var continueButton = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Continue'),
      );
      expect(continueButton.onPressed, isNull);

      container.read(importWizardProvider.notifier).setTargetAccount(accountId);
      await tester.pumpAndSettle();
      continueButton = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Continue'),
      );
      expect(continueButton.onPressed, isNotNull);

      // Step 3: preview — the fixture's 4 rows all map cleanly.
      await _tapContinue(tester);
      state = container.read(importWizardProvider);
      expect(state.step, ImportWizardStep.preview);
      final preview = state.preview!.value!;
      expect(preview.validCount, 4);
      expect(preview.errorCount, 0);

      // Step 4: duplicates — none in this fixture.
      await _tapContinue(tester);
      state = container.read(importWizardProvider);
      expect(state.step, ImportWizardStep.duplicates);
      expect(preview.rows.where((r) => r.isDuplicate), isEmpty);

      // Step 5: review and import.
      await _tapContinue(tester);
      state = container.read(importWizardProvider);
      expect(state.step, ImportWizardStep.review);
      await tester.tap(find.widgetWithText(FilledButton, 'Import'));
      await tester.pumpAndSettle();
      state = container.read(importWizardProvider);
      expect(state.importResult!.insertedCount, 4);

      final transactions = await db.select(db.transactions).get();
      expect(transactions.length, 4);
      expect(
        transactions.map((t) => t.amountMinor),
        containsAll([8432, 250000, 450, 1299]),
      );
      expect(transactions.every((t) => t.accountId == accountId), isTrue);

      await _closeDatabase(tester, db);
    });

    testWidgets('cannot leave the file step without picking', (tester) async {
      final (db, _) = await _pumpWizard(tester);
      final container = _container(tester);

      // No file picked: the Continue button is disabled.
      final continueButton = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Continue'),
      );
      expect(continueButton.onPressed, isNull);
      expect(container.read(importWizardProvider).step, ImportWizardStep.file);

      await _closeDatabase(tester, db);
    });
  });
}
