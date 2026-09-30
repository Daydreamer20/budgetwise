import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/features/transactions/presentation/quick_add_sheet.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// Seeds one USD cash account and one expense category.
Future<({String accountId, String categoryId})> _seedCashAndGroceries(
  AppDatabase db,
) async {
  final accountId = await db.accountsDao.createAccount(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'USD',
  );
  final categoryId = await db.categoriesDao.createCategory(
    name: 'Groceries',
    kind: CategoryKind.expense,
  );
  return (accountId: accountId, categoryId: categoryId);
}

/// Pumps a host screen with a button that opens [QuickAddSheet] modally,
/// like the center + button does in production.
///
/// The database can be seeded before pumping by passing an existing [db].
Future<AppDatabase> _pumpHost(
  WidgetTester tester,
  QuickAddSheet Function() sheet, {
  AppDatabase? db,
}) async {
  final database = db ?? openTestDatabase();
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
                builder: (_) => sheet(),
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

/// Taps keypad digits in order.
Future<void> _enterDigits(WidgetTester tester, String digits) async {
  for (final char in digits.split('')) {
    await tester.tap(find.byKey(Key('keypad-digit-$char')));
    await tester.pump();
  }
}

/// Taps the save button, scrolling it into view first.
Future<void> _tapSave(WidgetTester tester) async {
  final save = find.byKey(const Key('quickAddSave'));
  await tester.ensureVisible(save);
  await tester.pumpAndSettle();
  await tester.tap(save);
  await tester.pumpAndSettle();
}

Future<void> _pickGroceriesCategory(WidgetTester tester) async {
  final row = find.byKey(const Key('quickAddCategoryRow'));
  await tester.ensureVisible(row);
  await tester.pumpAndSettle();
  await tester.tap(row);
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(SimpleDialogOption, 'Groceries'));
  await tester.pumpAndSettle();
}

/// Switches the type segment, scrolling it into view first.
Future<void> _selectType(WidgetTester tester, String label) async {
  final segment = find.text(label);
  await tester.ensureVisible(segment);
  await tester.pumpAndSettle();
  await tester.tap(segment);
  await tester.pumpAndSettle();
}

/// Releases the database after the test body.
///
/// Cleanup must happen inside the test body, in this order: unmount the
/// widget tree (so Riverpod cancels its drift subscriptions, which makes
/// drift schedule an internal zero-duration timer), elapse the fake clock
/// (so that timer fires), then close the database.
Future<void> _closeDatabase(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(Container());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

void main() {
  group('QuickAddSheet', () {
    testWidgets('records an expense end to end', (tester) async {
      final db = await _pumpHost(tester, () => const QuickAddSheet());
      try {
        final seeds = await _seedCashAndGroceries(db);
        await _openSheet(tester);

        await _enterDigits(tester, '1234');
        expect(find.text(r'$12.34'), findsOneWidget);

        await _pickGroceriesCategory(tester);
        final noteField = find.byKey(const Key('quickAddNoteField'));
        await tester.ensureVisible(noteField);
        await tester.enterText(noteField, 'Weekly shop');
        // Two pumps: the second lets the text field's post-frame callbacks
        // (caret, selection overlay) settle. Without it, popping the sheet
        // on save can leave the fake async zone in a state where the
        // cleanup pumps below never complete.
        await tester.pump();
        await tester.pump();

        await _tapSave(tester);

        // One-shot read: watch().first leaves a stream subscription that
        // interferes with the fake-async cleanup below.
        final transactions = await db.select(db.transactions).get();
        expect(transactions, hasLength(1));
        final created = transactions.single;
        expect(created.type, TransactionType.expense);
        expect(created.amountMinor, 1234);
        expect(created.currencyCode, 'USD');
        expect(created.accountId, seeds.accountId);
        expect(created.categoryId, seeds.categoryId);
        expect(created.note, 'Weekly shop');
        expect(created.toAccountId, isNull);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('requires an amount greater than zero', (tester) async {
      final db = await _pumpHost(tester, () => const QuickAddSheet());
      try {
        await _seedCashAndGroceries(db);
        await _openSheet(tester);

        await _tapSave(tester);

        expect(find.byKey(const Key('quickAddError')), findsOneWidget);
        expect(find.text('Enter an amount greater than zero'), findsOneWidget);
        final transactions = await db.select(db.transactions).get();
        expect(transactions, isEmpty);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('requires a category for expenses', (tester) async {
      final db = await _pumpHost(tester, () => const QuickAddSheet());
      try {
        await _seedCashAndGroceries(db);
        await _openSheet(tester);

        await _enterDigits(tester, '500');
        await _tapSave(tester);

        expect(find.text('Select a category'), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('records a transfer between accounts', (tester) async {
      final db = await _pumpHost(tester, () => const QuickAddSheet());
      try {
        final cashId = await db.accountsDao.createAccount(
          name: 'Cash',
          type: AccountType.cash,
          currencyCode: 'USD',
        );
        final bankId = await db.accountsDao.createAccount(
          name: 'Bank',
          type: AccountType.bank,
          currencyCode: 'USD',
        );
        await _openSheet(tester);

        await _enterDigits(tester, '5000');
        await _selectType(tester, 'Transfer');

        // Transfers have no category.
        expect(find.byKey(const Key('quickAddCategoryRow')), findsNothing);

        // The destination picker excludes the source account. Accounts are
        // ordered by name, so "Bank" sorts before "Cash" and is the source.
        final toAccountRow = find.byKey(const Key('quickAddToAccountRow'));
        await tester.ensureVisible(toAccountRow);
        await tester.pumpAndSettle();
        await tester.tap(toAccountRow);
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(SimpleDialog),
            matching: find.text('Bank'),
          ),
          findsNothing,
        );
        await tester.tap(find.widgetWithText(SimpleDialogOption, 'Cash'));
        await tester.pumpAndSettle();

        await _tapSave(tester);

        final transactions = await db.select(db.transactions).get();
        expect(transactions, hasLength(1));
        final created = transactions.single;
        expect(created.type, TransactionType.transfer);
        expect(created.amountMinor, 5000);
        expect(created.accountId, bankId);
        expect(created.toAccountId, cashId);
        expect(created.categoryId, isNull);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('requires a transfer destination', (tester) async {
      final db = await _pumpHost(tester, () => const QuickAddSheet());
      try {
        await db.accountsDao.createAccount(
          name: 'Cash',
          type: AccountType.cash,
          currencyCode: 'USD',
        );
        await _openSheet(tester);

        await _enterDigits(tester, '100');
        await _selectType(tester, 'Transfer');

        await _tapSave(tester);

        expect(find.text('Select the destination account'), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('duplicate mode prefills the form', (tester) async {
      final db = openTestDatabase();
      try {
        final seeds = await _seedCashAndGroceries(db);
        final sourceId = await db.transactionsDao.createTransaction(
          type: TransactionType.expense,
          amountMinor: 999,
          currencyCode: 'USD',
          accountId: seeds.accountId,
          occurredAt: DateTime(2026, 9, 15),
          categoryId: seeds.categoryId,
          note: 'Original note',
        );
        final source = await (db.select(
          db.transactions,
        )..where((t) => t.id.equals(sourceId))).getSingleOrNull();

        await _pumpHost(
          tester,
          () => QuickAddSheet(duplicateOf: source),
          db: db,
        );
        await _openSheet(tester);

        expect(find.text(r'$9.99'), findsOneWidget);
        expect(find.text('Original note'), findsOneWidget);

        await _tapSave(tester);

        final transactions = await db.select(db.transactions).get();
        expect(transactions, hasLength(2));
        expect(transactions.map((t) => t.amountMinor), everyElement(999));
      } finally {
        await _closeDatabase(tester, db);
      }
    });
  });
}
