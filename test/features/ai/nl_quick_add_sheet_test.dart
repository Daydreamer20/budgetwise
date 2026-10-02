import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/features/ai/data/ai_providers.dart';
import 'package:budgetwise/features/transactions/presentation/quick_add_sheet.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import '../../core/database/test_database.dart';

/// Seeds one USD cash account plus the categories the keyword rules
/// resolve against.
Future<void> _seedAccountAndCategories(AppDatabase db) async {
  await db.accountsDao.createAccount(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'USD',
  );
  await db.categoriesDao.createCategory(
    name: 'Coffee',
    kind: CategoryKind.expense,
  );
  await db.categoriesDao.createCategory(
    name: 'Restaurants',
    kind: CategoryKind.expense,
  );
}

/// Pumps a host screen with a button that opens [QuickAddSheet] modally,
/// like the center + button does in production.
Future<AppDatabase> _pumpHost(
  WidgetTester tester, {
  bool nlEnabled = true,
}) async {
  final db = openTestDatabase();
  await _seedAccountAndCategories(db);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        nlQuickAddEnabledProvider.overrideWith(
          (ref) => Stream.value(nlEnabled),
        ),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              key: const Key('openSheetButton'),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => const QuickAddSheet(),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return db;
}

Future<void> _openSheet(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('openSheetButton')));
  await tester.pumpAndSettle();
}

Future<void> _openNlPanel(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('quickAddNlToggle')));
  await tester.pumpAndSettle();
}

Future<void> _enterNlText(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(const Key('quickAddNlField')), text);
  await tester.pump();
  await tester.pump();
}

Future<void> _closeDatabase(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

void main() {
  group('NL quick-add sheet', () {
    testWidgets('toggle opens the panel and hides the form', (tester) async {
      final db = await _pumpHost(tester);
      try {
        await _openSheet(tester);
        expect(find.byKey(const Key('quickAddNlToggle')), findsOneWidget);
        await _openNlPanel(tester);
        expect(find.byKey(const Key('quickAddNlPanel')), findsOneWidget);
        expect(find.byKey(const Key('quickAddNlField')), findsOneWidget);
        // The form is replaced, not stacked.
        expect(find.byKey(const Key('quickAddSave')), findsNothing);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('cancel returns to the form', (tester) async {
      final db = await _pumpHost(tester);
      try {
        await _openSheet(tester);
        await _openNlPanel(tester);
        await tester.tap(find.byKey(const Key('quickAddNlCancel')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('quickAddNlPanel')), findsNothing);
        expect(find.byKey(const Key('quickAddSave')), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('flag off hides the toggle', (tester) async {
      final db = await _pumpHost(tester, nlEnabled: false);
      try {
        await _openSheet(tester);
        expect(find.byKey(const Key('quickAddNlToggle')), findsNothing);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('successful parse prefills the form and never auto-saves', (
      tester,
    ) async {
      final db = await _pumpHost(tester);
      try {
        await _openSheet(tester);
        await _openNlPanel(tester);
        await _enterNlText(tester, 'coffee 4.50 at Starbucks yesterday');
        await tester.tap(find.byKey(const Key('quickAddNlParse')));
        await tester.pumpAndSettle();

        // Back on the form with the review notice…
        expect(find.byKey(const Key('quickAddNlPanel')), findsNothing);
        expect(find.byKey(const Key('nlParsedNotice')), findsOneWidget);
        // …showing what was understood…
        expect(find.text('Starbucks'), findsWidgets);
        expect(find.text('Coffee'), findsWidgets);
        final now = DateTime.now();
        final yesterday = DateTime(now.year, now.month, now.day - 1);
        expect(
          find.descendant(
            of: find.byKey(const Key('nlParsedNotice')),
            matching: find.text(DateFormat.yMd('en').format(yesterday)),
          ),
          findsOneWidget,
        );
        // …with the fields prefilled…
        final payeeField = tester.widget<TextFormField>(
          find.byKey(const Key('quickAddPayeeField')),
        );
        expect(payeeField.controller!.text, 'Starbucks');
        expect(find.text(r'$4.50'), findsWidgets);
        // …and nothing saved until the user taps Save.
        final rows = await db.select(db.transactions).get();
        expect(rows, isEmpty);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('parsed draft saves as a transaction on Save', (tester) async {
      final db = await _pumpHost(tester);
      try {
        await _openSheet(tester);
        await _openNlPanel(tester);
        await _enterNlText(tester, 'coffee 4.50 at Starbucks yesterday');
        await tester.tap(find.byKey(const Key('quickAddNlParse')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const Key('quickAddSave')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('quickAddSave')));
        await tester.pumpAndSettle();

        final rows = await db.select(db.transactions).get();
        expect(rows, hasLength(1));
        final row = rows.single;
        expect(row.amountMinor, 450);
        expect(row.payee, 'Starbucks');
        final now = DateTime.now();
        expect(row.occurredAt, DateTime(now.year, now.month, now.day - 1));
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('failed parse shows an error and offers use-as-note', (
      tester,
    ) async {
      final db = await _pumpHost(tester);
      try {
        await _openSheet(tester);
        await _openNlPanel(tester);
        await _enterNlText(tester, 'yesterday');
        await tester.tap(find.byKey(const Key('quickAddNlParse')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('quickAddNlError')), findsOneWidget);
        // The raw text is kept; using it as the note returns to the form.
        await tester.tap(find.byKey(const Key('quickAddNlUseAsNote')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('quickAddNlPanel')), findsNothing);
        final noteField = tester.widget<TextFormField>(
          find.byKey(const Key('quickAddNoteField')),
        );
        expect(noteField.controller!.text, 'yesterday');
        // Still nothing saved.
        final rows = await db.select(db.transactions).get();
        expect(rows, isEmpty);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('review notice can be dismissed', (tester) async {
      final db = await _pumpHost(tester);
      try {
        await _openSheet(tester);
        await _openNlPanel(tester);
        await _enterNlText(tester, 'coffee 4.50');
        await tester.tap(find.byKey(const Key('quickAddNlParse')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('nlParsedNotice')), findsOneWidget);
        await tester.tap(find.byKey(const Key('nlParsedNoticeDismiss')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('nlParsedNotice')), findsNothing);
        // The prefilled values stay.
        expect(find.text(r'$4.50'), findsWidgets);
      } finally {
        await _closeDatabase(tester, db);
      }
    });
  });
}
