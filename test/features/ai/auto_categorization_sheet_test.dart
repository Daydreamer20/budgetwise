import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/features/ai/data/ai_settings.dart';
import 'package:budgetwise/features/transactions/presentation/quick_add_sheet.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// Seeds one USD cash account and the expense categories the keyword
/// rules resolve against.
Future<({String coffeeId, String restaurantsId, String groceriesId})>
_seedAccountAndCategories(AppDatabase db) async {
  await db.accountsDao.createAccount(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'USD',
  );
  final coffeeId = await db.categoriesDao.createCategory(
    name: 'Coffee',
    kind: CategoryKind.expense,
  );
  final restaurantsId = await db.categoriesDao.createCategory(
    name: 'Restaurants',
    kind: CategoryKind.expense,
  );
  final groceriesId = await db.categoriesDao.createCategory(
    name: 'Groceries',
    kind: CategoryKind.expense,
  );
  return (
    coffeeId: coffeeId,
    restaurantsId: restaurantsId,
    groceriesId: groceriesId,
  );
}

/// Pumps a host screen with a button that opens [QuickAddSheet] modally,
/// like the center + button does in production.
Future<AppDatabase> _pumpHost(WidgetTester tester) async {
  final database = openTestDatabase();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(database)],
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
  return database;
}

/// Opens the sheet and waits for its streams to emit.
Future<void> _openSheet(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('openSheetButton')));
  await tester.pumpAndSettle();
}

/// Taps keypad digits in order, scrolling each into view first (the
/// payee/note fields push the keypad off-screen in the scrollable sheet).
Future<void> _enterDigits(WidgetTester tester, String digits) async {
  for (final char in digits.split('')) {
    final key = find.byKey(Key('keypad-digit-$char'));
    await tester.ensureVisible(key);
    await tester.pumpAndSettle();
    await tester.tap(key);
    await tester.pump();
  }
}

/// Enters the payee and lets the suggestion rebuild.
///
/// Two pumps: the second lets the text field's post-frame callbacks
/// (caret, selection overlay) settle, per the quick-add test lessons.
Future<void> _enterPayee(WidgetTester tester, String payee) async {
  final field = find.byKey(const Key('quickAddPayeeField'));
  await tester.ensureVisible(field);
  await tester.enterText(field, payee);
  await tester.pump();
  await tester.pump();
}

/// Taps the save button, scrolling it into view first.
Future<void> _tapSave(WidgetTester tester) async {
  final save = find.byKey(const Key('quickAddSave'));
  await tester.ensureVisible(save);
  await tester.pumpAndSettle();
  await tester.tap(save);
  await tester.pumpAndSettle();
}

/// Picks a category through the picker dialog (an explicit user choice).
Future<void> _pickCategory(WidgetTester tester, String name) async {
  final row = find.byKey(const Key('quickAddCategoryRow'));
  await tester.ensureVisible(row);
  await tester.pumpAndSettle();
  await tester.tap(row);
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(SimpleDialogOption, name));
  await tester.pumpAndSettle();
}

/// Releases the database after the test body: unmount, elapse the fake
/// clock (drift's stream-cancel timer), then close.
Future<void> _closeDatabase(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(Container());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

/// The live (non-deleted) transactions.
Future<List<Transaction>> _liveTransactions(AppDatabase db) async {
  final rows = await db.select(db.transactions).get();
  return rows.where((t) => t.deletedAt == null).toList();
}

void main() {
  group('auto-categorization in the quick-add sheet', () {
    testWidgets('keyword rule suggests the category with a badge', (
      tester,
    ) async {
      final db = await _pumpHost(tester);
      try {
        await _seedAccountAndCategories(db);
        await _openSheet(tester);

        await _enterPayee(tester, 'Starbucks');

        final row = find.byKey(const Key('quickAddCategoryRow'));
        expect(row, findsOneWidget);
        // The suggestion is shown, clearly marked as a suggestion.
        expect(
          find.descendant(of: row, matching: find.text('Coffee')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('quickAddSuggestedBadge')), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('save applies the suggestion when nothing was picked', (
      tester,
    ) async {
      final db = await _pumpHost(tester);
      try {
        final ids = await _seedAccountAndCategories(db);
        await _openSheet(tester);

        await _enterDigits(tester, '1000');
        await _enterPayee(tester, 'Starbucks SM Megamall');
        await _tapSave(tester);

        final transactions = await _liveTransactions(db);
        expect(transactions, hasLength(1));
        expect(transactions.single.categoryId, ids.coffeeId);
        // Accepting the suggestion is not a correction: the model stays
        // empty.
        expect(
          await db.categoryLearningDao.getCorrectionsForKeyword(
            'starbuckssmmegamall',
          ),
          isEmpty,
        );
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('explicit choice wins and records a correction', (
      tester,
    ) async {
      final db = await _pumpHost(tester);
      try {
        final ids = await _seedAccountAndCategories(db);
        await _openSheet(tester);

        await _enterDigits(tester, '1000');
        await _enterPayee(tester, 'Starbucks');
        // The user overrides the Coffee suggestion with Restaurants.
        await _pickCategory(tester, 'Restaurants');
        // The badge is gone: this is now an explicit choice.
        expect(find.byKey(const Key('quickAddSuggestedBadge')), findsNothing);
        await _tapSave(tester);

        final transactions = await _liveTransactions(db);
        expect(transactions, hasLength(1));
        expect(transactions.single.categoryId, ids.restaurantsId);
        expect(
          await db.categoryLearningDao.getCorrectionsForKeyword('starbucks'),
          <String, int>{ids.restaurantsId: 1},
        );
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('learned suggestion appears only after 3 corrections', (
      tester,
    ) async {
      final db = await _pumpHost(tester);
      try {
        final ids = await _seedAccountAndCategories(db);
        // Two prior corrections for an unknown payee: below the threshold.
        await db.categoryLearningDao.recordCorrection(
          keyword: 'titanena',
          categoryId: ids.restaurantsId,
        );
        await db.categoryLearningDao.recordCorrection(
          keyword: 'titanena',
          categoryId: ids.restaurantsId,
        );
        await _openSheet(tester);

        await _enterPayee(tester, 'Tita Nena');
        expect(find.byKey(const Key('quickAddSuggestedBadge')), findsNothing);

        // The third correction: the user explicitly picks Restaurants.
        await _enterDigits(tester, '1000');
        await _pickCategory(tester, 'Restaurants');
        await _tapSave(tester);
        expect(
          await db.categoryLearningDao.getCorrectionsForKeyword('titanena'),
          <String, int>{ids.restaurantsId: 3},
        );

        // Reopen: the learned suggestion now surfaces.
        await _openSheet(tester);
        await _enterPayee(tester, 'Tita Nena');
        expect(find.byKey(const Key('quickAddSuggestedBadge')), findsOneWidget);
        final row = find.byKey(const Key('quickAddCategoryRow'));
        expect(
          find.descendant(of: row, matching: find.text('Restaurants')),
          findsOneWidget,
        );
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets(
      'unknown payee suggests nothing and still requires a category',
      (tester) async {
        final db = await _pumpHost(tester);
        try {
          await _seedAccountAndCategories(db);
          await _openSheet(tester);

          await _enterDigits(tester, '1000');
          await _enterPayee(tester, 'Random Tailor Shop');
          expect(find.byKey(const Key('quickAddSuggestedBadge')), findsNothing);

          await _tapSave(tester);
          expect(find.text('Select a category'), findsOneWidget);
          expect(await _liveTransactions(db), isEmpty);
        } finally {
          await _closeDatabase(tester, db);
        }
      },
    );

    testWidgets('disabled flag hides suggestions entirely', (tester) async {
      final db = await _pumpHost(tester);
      try {
        await _seedAccountAndCategories(db);
        await AiSettings(db.settingsDao)
            .setAutoCategorizationEnabled(enabled: false);
        await _openSheet(tester);

        await _enterPayee(tester, 'Starbucks');
        expect(find.byKey(const Key('quickAddSuggestedBadge')), findsNothing);
        expect(
          find.descendant(
            of: find.byKey(const Key('quickAddCategoryRow')),
            matching: find.text('Coffee'),
          ),
          findsNothing,
        );
      } finally {
        await _closeDatabase(tester, db);
      }
    });
  });
}
