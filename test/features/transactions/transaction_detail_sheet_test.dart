import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/features/transactions/presentation/transaction_detail_sheet.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// Seeds one USD cash account, one expense category and one expense
/// transaction; returns the transaction id.
Future<String> _seedTransaction(AppDatabase db) async {
  final accountId = await db.accountsDao.createAccount(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'USD',
  );
  final categoryId = await db.categoriesDao.createCategory(
    name: 'Groceries',
    kind: CategoryKind.expense,
  );
  return await db.transactionsDao.createTransaction(
    type: TransactionType.expense,
    amountMinor: 2500,
    currencyCode: 'USD',
    accountId: accountId,
    occurredAt: DateTime(2026, 9, 20),
    categoryId: categoryId,
    payee: 'Corner store',
    note: 'Weekly shop',
  );
}

/// Pumps a host screen with a button that opens [TransactionDetailSheet]
/// modally for the seeded transaction.
Future<AppDatabase> _pumpHost(WidgetTester tester) async {
  final db = openTestDatabase();
  final transactionId = await _seedTransaction(db);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              key: const Key('openDetailButton'),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) =>
                    TransactionDetailSheet(transactionId: transactionId),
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

/// Releases the database after the test body (see testAccountsScreen for
/// why the cleanup order matters).
Future<void> _closeDatabase(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(Container());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

Future<void> _openDetail(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('openDetailButton')));
  await tester.pumpAndSettle();
}

void main() {
  group('TransactionDetailSheet', () {
    testWidgets('shows the transaction details', (tester) async {
      final db = await _pumpHost(tester);
      try {
        await _openDetail(tester);

        expect(
          find.byKey(const Key('transactionDetailAmount')),
          findsOneWidget,
        );
        expect(find.text(r'-$25.00'), findsOneWidget);
        expect(find.text('Cash'), findsOneWidget);
        expect(find.text('Groceries'), findsOneWidget);
        expect(find.text('Corner store'), findsOneWidget);
        expect(find.text('Weekly shop'), findsOneWidget);
        expect(find.text('Expense'), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('edit updates the transaction', (tester) async {
      final db = await _pumpHost(tester);
      try {
        await _openDetail(tester);

        await tester.tap(find.byKey(const Key('transactionDetailEdit')));
        await tester.pumpAndSettle();

        // The editor opens prefilled with the current amount (unsigned).
        expect(find.text(r'-$25.00'), findsOneWidget);
        expect(find.text(r'$25.00'), findsOneWidget);
        expect(find.byKey(const Key('quickAddAmount')), findsOneWidget);

        // Append a digit: 2500 -> 25000 minor units ($250.00).
        await tester.tap(find.byKey(const Key('keypad-digit-0')));
        await tester.pump();
        expect(find.text(r'$250.00'), findsOneWidget);

        final save = find.byKey(const Key('quickAddSave'));
        await tester.ensureVisible(save);
        await tester.pumpAndSettle();
        await tester.tap(save);
        await tester.pumpAndSettle();

        // The detail sheet reflects the update.
        expect(
          find.byKey(const Key('transactionDetailAmount')),
          findsOneWidget,
        );
        expect(find.text(r'-$250.00'), findsOneWidget);

        final transactions = await db.select(db.transactions).get();
        expect(transactions.single.amountMinor, 25000);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('delete soft-deletes and undo restores', (tester) async {
      final db = await _pumpHost(tester);
      try {
        await _openDetail(tester);

        await tester.tap(find.byKey(const Key('transactionDetailDelete')));
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsOneWidget);
        await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
        await tester.pumpAndSettle();

        // The sheet closes and a snackbar offers undo.
        expect(find.byType(TransactionDetailSheet), findsNothing);
        expect(find.text('Transaction deleted'), findsOneWidget);
        // Soft-deleted rows are excluded, like watchTransactions does.
        final remaining = await (db.select(
          db.transactions,
        )..where((t) => t.deletedAt.isNull())).get();
        expect(remaining, isEmpty);

        await tester.tap(find.text('Undo'));
        await tester.pumpAndSettle();

        final restored = await db.select(db.transactions).get();
        expect(restored, hasLength(1));
        expect(restored.single.amountMinor, 2500);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('duplicate opens a prefilled quick-add sheet', (tester) async {
      final db = await _pumpHost(tester);
      try {
        await _openDetail(tester);

        await tester.tap(find.byKey(const Key('transactionDetailDuplicate')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('quickAddAmount')), findsOneWidget);
        expect(find.text(r'$25.00'), findsOneWidget);
        // The note field in the quick-add sheet is prefilled. The detail
        // sheet behind it also shows the note, so check the field directly.
        final noteField = tester.widget<TextFormField>(
          find.byKey(const Key('quickAddNoteField')),
        );
        expect(noteField.controller?.text, 'Weekly shop');

        final save = find.byKey(const Key('quickAddSave'));
        await tester.ensureVisible(save);
        await tester.pumpAndSettle();
        await tester.tap(save);
        await tester.pumpAndSettle();

        final transactions = await db.select(db.transactions).get();
        expect(transactions, hasLength(2));
      } finally {
        await _closeDatabase(tester, db);
      }
    });
  });
}
