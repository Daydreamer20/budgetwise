import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/money/money.dart';
import 'package:budgetwise/core/money/money_format.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/transactions/presentation/quick_add_sheet.dart';
import 'package:budgetwise/features/transactions/presentation/transaction_detail_sheet.dart';
import 'package:budgetwise/features/transactions/transactions_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import '../../core/database/test_database.dart';

/// Seeded ids: one USD cash account, one expense category, and transaction
/// ids for the rows the tests interact with.
typedef _Seed = ({
  String accountId,
  String categoryId,
  String todayExpenseId,
  String olderExpenseId,
});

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
  final today = dateOnly(DateTime.now());
  final todayExpenseId = await db.transactionsDao.createTransaction(
    type: TransactionType.expense,
    amountMinor: 1000,
    currencyCode: 'USD',
    accountId: accountId,
    occurredAt: today,
    categoryId: categoryId,
    payee: 'Store',
  );
  await db.transactionsDao.createTransaction(
    type: TransactionType.income,
    amountMinor: 5000,
    currencyCode: 'USD',
    accountId: accountId,
    occurredAt: today,
  );
  await db.transactionsDao.createTransaction(
    type: TransactionType.expense,
    amountMinor: 2000,
    currencyCode: 'USD',
    accountId: accountId,
    occurredAt: dayBefore(today),
    categoryId: categoryId,
  );
  final olderExpenseId = await db.transactionsDao.createTransaction(
    type: TransactionType.expense,
    amountMinor: 7000,
    currencyCode: 'USD',
    accountId: accountId,
    occurredAt: previousMonthlyPeriod(monthlyPeriod(today)).start,
    categoryId: categoryId,
  );
  return (
    accountId: accountId,
    categoryId: categoryId,
    todayExpenseId: todayExpenseId,
    olderExpenseId: olderExpenseId,
  );
}

/// Pumps [TransactionsScreen] on an in-memory database, seeded unless
/// [seed] is false. Returns the database and the seed record (null when
/// [seed] is false).
Future<(AppDatabase, _Seed?)> _pumpScreen(
  WidgetTester tester, {
  bool seed = true,
}) async {
  final db = openTestDatabase();
  final seeded = seed ? await _seedList(db) : null;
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
  return (db, seeded);
}

/// Releases the database after the test body (unmount first so drift's
/// stream teardown can't hang fake-async cleanup).
Future<void> _closeDatabase(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

String _monthLabel(DateTime date) =>
    DateFormat.yMMM('en_US').format(monthlyPeriod(date).start);

/// Reads the value text of a month-totals row (income/expenses/net).
String _totalText(WidgetTester tester, String kind) {
  final row = find.byKey(Key('monthTotal-$kind-USD'));
  final texts = find.descendant(of: row, matching: find.byType(Text));
  return tester.widget<Text>(texts.at(1)).data!;
}

/// Formats [minor] USD for display assertions (test locale is en_US).
String _fmt(int minor) => formatMoney(
  Money(minorUnits: minor, currencyCode: 'USD'),
  locale: 'en_US',
);

void main() {
  group('TransactionsScreen', () {
    testWidgets('shows day groups and month totals', (tester) async {
      final (db, _) = await _pumpScreen(tester);
      try {
        // On the 1st of the month, "yesterday" falls in the previous
        // period and is not on the current page.
        final page = monthlyPeriod(dateOnly(DateTime.now()));
        final hasYesterday = page.contains(dayBefore(dateOnly(DateTime.now())));

        // Day grouping headers.
        expect(find.text('Today'), findsOneWidget);
        expect(
          find.text('Yesterday'),
          hasYesterday ? findsOneWidget : findsNothing,
        );
        // Current-month label.
        expect(find.text(_monthLabel(DateTime.now())), findsOneWidget);

        // Month totals: income $50.00, expenses $10.00 (+$20.00 yesterday
        // when it is on this page), net the difference.
        // (The previous month's $70.00 expense is not in this month.)
        final expensesMinor = 1000 + (hasYesterday ? 2000 : 0);
        expect(_totalText(tester, 'income'), r'$50.00');
        expect(_totalText(tester, 'expenses'), _fmt(expensesMinor));
        expect(_totalText(tester, 'net'), _fmt(5000 - expensesMinor));

        // The older transaction is not loaded yet.
        expect(find.byKey(const Key('loadOlderButton')), findsOneWidget);
        expect(find.text(r'$70.00'), findsNothing);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('tapping a row opens the detail sheet', (tester) async {
      final (db, seed) = await _pumpScreen(tester);
      try {
        await tester.tap(find.byKey(Key('txTile-${seed!.todayExpenseId}')));
        await tester.pumpAndSettle();

        expect(find.byType(TransactionDetailSheet), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('delete and undo update the list reactively', (tester) async {
      final (db, seed) = await _pumpScreen(tester);
      try {
        final tile = find.byKey(Key('txTile-${seed!.todayExpenseId}'));
        await tester.pumpAndSettle();
        expect(tile, findsOneWidget);

        await tester.tap(tile);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('transactionDetailDelete')));
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsOneWidget);
        await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
        await tester.pumpAndSettle();

        // The sheet closes, the snackbar offers undo, the row is gone.
        expect(find.byType(TransactionDetailSheet), findsNothing);
        expect(find.text('Transaction deleted'), findsOneWidget);
        expect(tile, findsNothing);

        await tester.tap(find.text('Undo'));
        await tester.pumpAndSettle();

        // Undo restores the row without a restart.
        expect(tile, findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('load older reveals the previous month', (tester) async {
      final (db, seed) = await _pumpScreen(tester);
      try {
        final olderTile = find.byKey(Key('txTile-${seed!.olderExpenseId}'));
        expect(olderTile, findsNothing);

        final loadOlder = find.byKey(const Key('loadOlderButton'));
        await tester.scrollUntilVisible(loadOlder, 400);
        await tester.pumpAndSettle();
        await tester.tap(loadOlder);
        await tester.pumpAndSettle();

        // The older month renders below the fold; scroll it into view.
        await tester.scrollUntilVisible(olderTile, 400);
        await tester.pumpAndSettle();

        expect(olderTile, findsOneWidget);
        expect(
          find.descendant(of: olderTile, matching: find.text(r'-$70.00')),
          findsOneWidget,
        );
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('switching months changes the grouping base', (tester) async {
      final (db, _) = await _pumpScreen(tester);
      try {
        await tester.tap(find.byKey(const Key('monthPrevious')));
        await tester.pumpAndSettle();

        final today = dateOnly(DateTime.now());
        final prevStart = previousMonthlyPeriod(monthlyPeriod(today)).start;
        expect(find.text(_monthLabel(prevStart)), findsOneWidget);
        // Only the previous month's transaction is visible now.
        expect(find.text('Today'), findsNothing);
        // On the 1st of the month the seeded "yesterday" transaction also
        // lands in the previous period.
        final prevPeriod = previousMonthlyPeriod(monthlyPeriod(today));
        final prevExpensesMinor =
            7000 + (prevPeriod.contains(dayBefore(today)) ? 2000 : 0);
        expect(find.text(_fmt(prevExpensesMinor)), findsOneWidget);
        expect(_totalText(tester, 'income'), r'$0.00');
        expect(_totalText(tester, 'expenses'), _fmt(prevExpensesMinor));
        expect(_totalText(tester, 'net'), _fmt(-prevExpensesMinor));
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('inserting a transaction updates the list live', (
      tester,
    ) async {
      final (db, seed) = await _pumpScreen(tester);
      try {
        await db.transactionsDao.createTransaction(
          type: TransactionType.expense,
          amountMinor: 999,
          currencyCode: 'USD',
          accountId: seed!.accountId,
          occurredAt: dateOnly(DateTime.now()),
          categoryId: seed.categoryId,
          payee: 'Live insert',
        );
        await tester.pumpAndSettle();

        expect(find.text('Live insert'), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('empty state offers to add a transaction', (tester) async {
      final (db, _) = await _pumpScreen(tester, seed: false);
      try {
        expect(find.text('No transactions yet'), findsOneWidget);

        await tester.tap(find.byKey(const Key('emptyAddButton')));
        await tester.pumpAndSettle();

        expect(find.byType(QuickAddSheet), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });
  });
}
