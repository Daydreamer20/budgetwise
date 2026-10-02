import 'dart:convert';
import 'dart:typed_data';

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

/// Fake file source returning a 120-row CSV whose dates are all invalid,
/// so every row lands in the preview's error report.
class _BadFileSource implements ImportFileSource {
  @override
  Future<PickedImportFile?> pickCsv() async {
    final buffer = StringBuffer('Date,Description,Amount\n');
    for (var i = 0; i < 120; i++) {
      buffer.writeln('not-a-date,Bad row $i,-${i + 1}.00');
    }
    return PickedImportFile(
      name: 'bad.csv',
      bytes: Uint8List.fromList(utf8.encode(buffer.toString())),
    );
  }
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
        importFileSourceProvider.overrideWithValue(_BadFileSource()),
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
  group('import preview pagination', () {
    testWidgets('error report caps at 100 cards with show-more', (
      tester,
    ) async {
      final (db, accountId) = await _pumpWizard(tester);
      final container = _container(tester);
      try {
        await tester.tap(find.text('Choose CSV file'));
        await tester.pumpAndSettle();
        await _tapContinue(tester);
        container
            .read(importWizardProvider.notifier)
            .setTargetAccount(accountId);
        await tester.pumpAndSettle();
        await _tapContinue(tester);

        final preview = container.read(importWizardProvider).preview!.value!;
        expect(preview.errorCount, 120);

        // The report caps at 100 error cards; the rest wait behind the
        // show-more button.
        await tester.scrollUntilVisible(
          find.byKey(const Key('importPreviewShowMore')),
          500,
        );
        await tester.pumpAndSettle();
        expect(find.text('Row 100', skipOffstage: false), findsOneWidget);
        expect(find.text('Row 101', skipOffstage: false), findsNothing);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('show-more reveals the remaining error cards', (tester) async {
      final (db, accountId) = await _pumpWizard(tester);
      final container = _container(tester);
      try {
        await tester.tap(find.text('Choose CSV file'));
        await tester.pumpAndSettle();
        await _tapContinue(tester);
        container
            .read(importWizardProvider.notifier)
            .setTargetAccount(accountId);
        await tester.pumpAndSettle();
        await _tapContinue(tester);

        await tester.scrollUntilVisible(
          find.byKey(const Key('importPreviewShowMore')),
          500,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('importPreviewShowMore')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('importPreviewShowMore')), findsNothing);
        await tester.scrollUntilVisible(find.text('Row 120'), 500);
        await tester.pumpAndSettle();
        expect(find.text('Row 120'), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });
  });
}
