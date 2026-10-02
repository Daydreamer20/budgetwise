import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/transactions/presentation/transaction_detail_sheet.dart';
import 'package:budgetwise/features/transactions/transactions_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// Wide surface: at 1280dp the transactions screen uses the two-pane
/// layout; also landscape, which the chart tests reuse.
const _wideSurface = Size(1280, 800);

/// Narrow phone surface: the screen keeps the single-column sheet
/// behavior.
const _narrowSurface = Size(390, 844);

typedef _Seed = ({String accountId, String categoryId, String expenseId});

Future<_Seed> _seedList(AppDatabase db) async {
  final accountId = await db.accountsDao.createAccount(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'USD',
  );
  final categoryId = await db.categoriesDao.createCategory(
    name: 'Groceries',
    kind: CategoryKind.expense,
  );
  final expenseId = await db.transactionsDao.createTransaction(
    type: TransactionType.expense,
    amountMinor: 1000,
    currencyCode: 'USD',
    accountId: accountId,
    occurredAt: dateOnly(DateTime.now()),
    categoryId: categoryId,
    payee: 'Store',
  );
  return (accountId: accountId, categoryId: categoryId, expenseId: expenseId);
}

/// Pumps [TransactionsScreen] on an in-memory database at [surface].
Future<({AppDatabase db, _Seed seed})> _pumpScreen(
  WidgetTester tester, {
  Size surface = _wideSurface,
}) async {
  tester.view.physicalSize = surface;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final db = openTestDatabase();
  final seed = await _seedList(db);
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
  return (db: db, seed: seed);
}

/// Releases the database after the test body (unmount first so drift's
/// stream teardown can't hang fake-async cleanup).
Future<void> _closeDatabase(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

/// Taps the seeded expense tile on a wide screen, selecting it.
Future<void> _selectExpense(WidgetTester tester, _Seed seed) async {
  await tester.tap(find.byKey(Key('txTile-${seed.expenseId}')));
  await tester.pumpAndSettle();
}

void main() {
  group('TransactionsScreen two-pane', () {
    testWidgets('right pane shows the empty state when nothing is selected', (
      tester,
    ) async {
      final pumped = await _pumpScreen(tester);
      final db = pumped.db;
      try {
        expect(find.text('Select a transaction'), findsOneWidget);
        expect(find.byKey(const Key('transactionDetailAmount')), findsNothing);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('tapping a tile selects it instead of opening a sheet', (
      tester,
    ) async {
      final (:db, :seed) = await _pumpScreen(tester);
      try {
        await _selectExpense(tester, seed);
        // The detail renders inline in the right pane; no modal sheet.
        expect(find.byType(TransactionDetailSheet), findsNothing);
        expect(
          find.byKey(const Key('transactionDetailAmount')),
          findsOneWidget,
        );
        expect(
          tester.widget<ListTile>(find.byKey(Key('txTile-${seed.expenseId}'))),
          isA<ListTile>().having((t) => t.selected, 'selected', isTrue),
        );
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('selection survives list updates', (tester) async {
      final (:db, :seed) = await _pumpScreen(tester);
      try {
        await _selectExpense(tester, seed);
        // A reactive list update (a new transaction lands).
        await db.transactionsDao.createTransaction(
          type: TransactionType.expense,
          amountMinor: 2500,
          currencyCode: 'USD',
          accountId: seed.accountId,
          occurredAt: dateOnly(DateTime.now()),
          categoryId: seed.categoryId,
          payee: 'Market',
        );
        await tester.pumpAndSettle();
        // The detail pane still shows the originally selected transaction.
        expect(
          find.byKey(const Key('transactionDetailAmount')),
          findsOneWidget,
        );
        expect(
          tester
              .widget<ListTile>(find.byKey(Key('txTile-${seed.expenseId}')))
              .selected,
          isTrue,
        );
        expect(find.text('Market'), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('deleting the selected transaction clears it; undo restores', (
      tester,
    ) async {
      final (:db, :seed) = await _pumpScreen(tester);
      try {
        await _selectExpense(tester, seed);
        // Delete from the right-pane detail (not from a sheet).
        await tester.tap(find.byKey(const Key('transactionDetailDelete')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.widgetWithText(FilledButton, 'Delete'),
          ),
        );
        await tester.pumpAndSettle();
        // Selection cleared: the pane is back to the empty state and the
        // row is gone from the list.
        expect(find.text('Select a transaction'), findsOneWidget);
        expect(find.byKey(Key('txTile-${seed.expenseId}')), findsNothing);
        // Undo restores the row (the pane stays on the empty state —
        // the selection was cleared by the delete).
        await tester.tap(find.text('Undo'));
        await tester.pumpAndSettle();
        expect(find.byKey(Key('txTile-${seed.expenseId}')), findsOneWidget);
        expect(find.text('Select a transaction'), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('narrow screens keep the sheet behavior', (tester) async {
      final (:db, :seed) = await _pumpScreen(tester, surface: _narrowSurface);
      try {
        await tester.tap(find.byKey(Key('txTile-${seed.expenseId}')));
        await tester.pumpAndSettle();
        // The detail opens as a modal sheet, and no inline detail pane
        // exists below the 840dp breakpoint.
        expect(find.byType(TransactionDetailSheet), findsOneWidget);
        expect(find.text('Select a transaction'), findsNothing);
      } finally {
        await _closeDatabase(tester, db);
      }
    });
  });
}
