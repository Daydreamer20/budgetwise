import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/money/money_format.dart';
import 'package:budgetwise/features/accounts/domain/account_balance.dart';
import 'package:budgetwise/features/transactions/presentation/quick_add_sheet.dart';
import 'package:budgetwise/features/transactions/presentation/transaction_detail_sheet.dart';
import 'package:budgetwise/features/transactions/transactions_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// Seeds one USD cash account (opening balance $50.00) and one expense
/// category. Returns the account id.
Future<String> _seedCashAndGroceries(AppDatabase db) async {
  final accountId = await db.accountsDao.createAccount(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'USD',
    openingBalanceMinor: 5000,
  );
  await db.categoriesDao.createCategory(
    name: 'Groceries',
    kind: CategoryKind.expense,
  );
  return accountId;
}

/// Pumps [TransactionsScreen] on an in-memory database.
Future<void> _pumpScreen(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: TransactionsScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Releases the database after the test body (unmount first so drift's
/// stream teardown can't hang fake-async cleanup).
Future<void> _closeDatabase(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

/// Re-derives the account balance from one-shot reads (watch().first would
/// leave a stream subscription that hangs fake-async cleanup).
Future<String> _balanceText(AppDatabase db, String accountId) async {
  final accounts = await db.select(db.accounts).get();
  final transactions = await db.select(db.transactions).get();
  final balance = AccountBalance.of(
    accounts.singleWhere((a) => a.id == accountId),
    transactions,
  );
  return formatMoney(balance, locale: 'en_US');
}

/// Reads the value text of a month-totals row (income/expenses/net).
String _totalText(WidgetTester tester, String kind) {
  final row = find.byKey(Key('monthTotal-$kind-USD'));
  final texts = find.descendant(of: row, matching: find.byType(Text));
  return tester.widget<Text>(texts.at(1)).data!;
}

/// Opens the quick-add sheet from the screen's FAB.
Future<void> _openQuickAdd(WidgetTester tester) async {
  await tester.tap(find.byType(FloatingActionButton));
  await tester.pumpAndSettle();
  expect(find.byType(QuickAddSheet), findsOneWidget);
}

/// Taps keypad digits in order.
Future<void> _enterDigits(WidgetTester tester, String digits) async {
  for (final char in digits.split('')) {
    await tester.tap(find.byKey(Key('keypad-digit-$char')));
    await tester.pump();
  }
}

/// Picks the 'Groceries' category from the category dialog.
Future<void> _pickGroceriesCategory(WidgetTester tester) async {
  final row = find.byKey(const Key('quickAddCategoryRow'));
  await tester.ensureVisible(row);
  await tester.pumpAndSettle();
  await tester.tap(row);
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(SimpleDialogOption, 'Groceries'));
  await tester.pumpAndSettle();
}

/// Enters [text] into the field keyed [key]. Two pumps: the second lets the
/// text field's post-frame callbacks settle before the sheet is popped.
Future<void> _enterFieldText(
  WidgetTester tester,
  String key,
  String text,
) async {
  final field = find.byKey(Key(key));
  await tester.ensureVisible(field);
  await tester.pumpAndSettle();
  await tester.enterText(field, text);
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

/// Adds an expense through the real quick-add sheet UI and returns the
/// created transaction id (read with a one-shot query).
Future<String> _addExpenseViaUi(
  WidgetTester tester,
  AppDatabase db, {
  required String digits,
  required String payee,
}) async {
  await _openQuickAdd(tester);
  await _enterDigits(tester, digits);
  await _pickGroceriesCategory(tester);
  await _enterFieldText(tester, 'quickAddPayeeField', payee);
  await _tapSave(tester);

  final rows = await db.select(db.transactions).get();
  expect(rows, hasLength(1));
  return rows.single.id;
}

void main() {
  group('Phase 1 flows', () {
    testWidgets('add-expense happy path updates list, totals, and balance', (
      tester,
    ) async {
      final db = openTestDatabase();
      final accountId = await _seedCashAndGroceries(db);
      await _pumpScreen(tester, db);
      try {
        // No transactions yet, so no totals rows render.
        expect(find.byKey(const Key('monthTotal-expenses-USD')), findsNothing);

        final transactionId = await _addExpenseViaUi(
          tester,
          db,
          digits: '2500',
          payee: 'Corner store',
        );

        // The sheet closed and the new row is in the day-grouped list.
        expect(find.byType(QuickAddSheet), findsNothing);
        expect(find.text('Today'), findsOneWidget);
        expect(find.text('Corner store'), findsOneWidget);
        final tile = find.byKey(Key('txTile-$transactionId'));
        expect(tile, findsOneWidget);
        expect(
          find.descendant(of: tile, matching: find.text(r'-$25.00')),
          findsOneWidget,
        );

        // The month header totals and the derived balance re-derive.
        expect(_totalText(tester, 'expenses'), r'$25.00');
        expect(_totalText(tester, 'net'), r'-$25.00');
        expect(await _balanceText(db, accountId), r'$25.00');
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('edit updates the list, totals, and balance', (tester) async {
      final db = openTestDatabase();
      final accountId = await _seedCashAndGroceries(db);
      await _pumpScreen(tester, db);
      try {
        final transactionId = await _addExpenseViaUi(
          tester,
          db,
          digits: '2500',
          payee: 'Corner store',
        );

        await tester.tap(find.text('Corner store'));
        await tester.pumpAndSettle();
        expect(find.byType(TransactionDetailSheet), findsOneWidget);

        await tester.tap(find.byKey(const Key('transactionDetailEdit')));
        await tester.pumpAndSettle();

        // The editor opens prefilled at $25.00; appending a digit makes it
        // $250.00.
        await tester.tap(find.byKey(const Key('keypad-digit-0')));
        await tester.pump();
        expect(find.text(r'$250.00'), findsOneWidget);
        await _tapSave(tester);

        // Dismiss the detail sheet back to the list.
        final detailContext = tester.element(
          find.byType(TransactionDetailSheet),
        );
        Navigator.of(detailContext).pop();
        await tester.pumpAndSettle();

        final tile = find.byKey(Key('txTile-$transactionId'));
        expect(tile, findsOneWidget);
        expect(
          find.descendant(of: tile, matching: find.text(r'-$250.00')),
          findsOneWidget,
        );
        expect(_totalText(tester, 'expenses'), r'$250.00');
        expect(_totalText(tester, 'net'), r'-$250.00');
        expect(await _balanceText(db, accountId), r'-$200.00');
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('delete and undo restore the list, totals, and balance', (
      tester,
    ) async {
      final db = openTestDatabase();
      final accountId = await _seedCashAndGroceries(db);
      await _pumpScreen(tester, db);
      try {
        await _addExpenseViaUi(
          tester,
          db,
          digits: '2500',
          payee: 'Corner store',
        );

        await tester.tap(find.text('Corner store'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('transactionDetailDelete')));
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsOneWidget);
        await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
        await tester.pumpAndSettle();

        // The row is gone, the totals card empties, and the balance is back
        // to the opening balance.
        expect(find.byType(TransactionDetailSheet), findsNothing);
        expect(find.text('Transaction deleted'), findsOneWidget);
        expect(find.text('Corner store'), findsNothing);
        expect(find.byKey(const Key('monthTotal-expenses-USD')), findsNothing);
        expect(await _balanceText(db, accountId), r'$50.00');

        await tester.tap(find.text('Undo'));
        await tester.pumpAndSettle();

        // Undo restores the row, the totals, and the balance.
        expect(find.text('Corner store'), findsOneWidget);
        expect(_totalText(tester, 'expenses'), r'$25.00');
        expect(_totalText(tester, 'net'), r'-$25.00');
        expect(await _balanceText(db, accountId), r'$25.00');
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('transfer updates both account balances', (tester) async {
      final db = openTestDatabase();
      final cashId = await db.accountsDao.createAccount(
        name: 'Cash',
        type: AccountType.cash,
        currencyCode: 'USD',
        openingBalanceMinor: 5000,
      );
      final savingsId = await db.accountsDao.createAccount(
        name: 'Savings',
        type: AccountType.bank,
        currencyCode: 'USD',
      );
      await _pumpScreen(tester, db);
      try {
        await _openQuickAdd(tester);

        final transferSegment = find.text('Transfer');
        await tester.ensureVisible(transferSegment);
        await tester.pumpAndSettle();
        await tester.tap(transferSegment);
        await tester.pumpAndSettle();

        final fromRow = find.byKey(const Key('quickAddAccountRow'));
        await tester.ensureVisible(fromRow);
        await tester.pumpAndSettle();
        await tester.tap(fromRow);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(Key('account-option-$cashId')));
        await tester.pumpAndSettle();

        final toRow = find.byKey(const Key('quickAddToAccountRow'));
        await tester.ensureVisible(toRow);
        await tester.pumpAndSettle();
        await tester.tap(toRow);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(Key('account-option-$savingsId')));
        await tester.pumpAndSettle();

        // The extra transfer rows push the keypad below the fold; scroll it
        // into view first (tapping an off-screen widget is a silent no-op).
        await tester.ensureVisible(find.byKey(const Key('keypad-digit-1')));
        await tester.pumpAndSettle();

        await _enterDigits(tester, '1000');
        expect(find.text(r'$10.00'), findsOneWidget);
        await _tapSave(tester);

        // Transfers are excluded from income/expense totals, so a
        // transfer-only month renders no totals rows at all.
        expect(find.byKey(const Key('monthTotal-expenses-USD')), findsNothing);
        expect(find.byKey(const Key('monthTotal-income-USD')), findsNothing);

        final rows = await db.select(db.transactions).get();
        expect(rows, hasLength(1));
        expect(await _balanceText(db, cashId), r'$40.00');
        expect(await _balanceText(db, savingsId), r'$10.00');
      } finally {
        await _closeDatabase(tester, db);
      }
    });
  });
}
