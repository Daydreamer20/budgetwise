import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/dashboard/dashboard_screen.dart';
import 'package:budgetwise/features/transactions/presentation/quick_add_sheet.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/database/test_database.dart';

typedef _Seed = ({String accountId, List<String> transactionIds});

Future<_Seed> _seed(AppDatabase db, {int transactionCount = 2}) async {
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
  // Income first so the list is not in insertion order.
  final ids = <String>[
    await db.transactionsDao.createTransaction(
      type: TransactionType.income,
      amountMinor: 5000,
      currencyCode: 'USD',
      accountId: accountId,
      occurredAt: today,
    ),
  ];
  for (var i = 0; i < transactionCount - 1; i++) {
    ids.add(
      await db.transactionsDao.createTransaction(
        type: TransactionType.expense,
        amountMinor: 1000,
        currencyCode: 'USD',
        accountId: accountId,
        occurredAt: DateTime(today.year, today.month, today.day - i),
        categoryId: categoryId,
        payee: 'Store $i',
      ),
    );
  }
  return (accountId: accountId, transactionIds: ids);
}

/// Pumps [DashboardScreen] on an in-memory database inside a test router.
///
/// The router serves '/accounts' and '/transactions' as markers so the
/// empty-state and "see all" navigation can be asserted.
Future<(AppDatabase, GoRouter)> _pumpScreen(
  WidgetTester tester,
  AppDatabase db,
) async {
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(path: '/', builder: (context, state) => const DashboardScreen()),
      GoRoute(
        path: '/accounts',
        builder: (context, state) => const Text('accounts page'),
      ),
      GoRoute(
        path: '/transactions',
        builder: (context, state) => const Text('transactions page'),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: MaterialApp.router(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (db, router);
}

/// Releases the database after the test body (unmount first so drift's
/// stream teardown can't hang fake-async cleanup).
Future<void> _closeDatabase(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

/// Reads the value text of a dashboard totals row (income/expenses/net).
String _totalText(WidgetTester tester, String kind) {
  final row = find.byKey(Key('dashTotal-$kind-USD'));
  final texts = find.descendant(of: row, matching: find.byType(Text));
  return tester.widget<Text>(texts.at(1)).data!;
}

String _monthLabel() =>
    DateFormat.yMMM('en_US').format(monthlyPeriod(DateTime.now()).start);

void main() {
  group('DashboardScreen', () {
    testWidgets('shows current-period summary totals', (tester) async {
      // The debts card above the summary pushes the recent-transactions
      // section below the default 600px test viewport, and ListView only
      // builds visible children — use a taller surface.
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      final db = openTestDatabase();
      await _seed(db);
      await _pumpScreen(tester, db);
      try {
        expect(find.text(_monthLabel()), findsOneWidget);
        expect(_totalText(tester, 'income'), r'$50.00');
        expect(_totalText(tester, 'expenses'), r'$10.00');
        expect(_totalText(tester, 'net'), r'$40.00');
        expect(find.text('Recent transactions'), findsOneWidget);
      } finally {
        tester.view.resetPhysicalSize();
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('recent list is capped and see-all navigates', (tester) async {
      // The budget card above the summary pushes tiles below the default
      // 600px test viewport, and ListView only builds visible children —
      // use a taller surface so all tiles exist for the assertions.
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      final db = openTestDatabase();
      final seed = await _seed(db, transactionCount: 6);
      final (_, router) = await _pumpScreen(tester, db);
      try {
        for (final id in seed.transactionIds.take(5)) {
          expect(find.byKey(Key('txTile-$id')), findsOneWidget);
        }
        expect(
          find.byKey(Key('txTile-${seed.transactionIds[5]}')),
          findsNothing,
        );

        await tester.tap(find.byKey(const Key('dashSeeAll')));
        await tester.pumpAndSettle();
        expect(router.state.matchedLocation, '/transactions');
        expect(find.text('transactions page'), findsOneWidget);
      } finally {
        tester.view.resetPhysicalSize();
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('no accounts shows empty state with accounts CTA', (
      tester,
    ) async {
      final db = openTestDatabase();
      final (_, router) = await _pumpScreen(tester, db);
      try {
        expect(find.text('Add your first account'), findsOneWidget);
        await tester.tap(find.byKey(const Key('dashNoAccountsCta')));
        await tester.pumpAndSettle();
        expect(router.state.matchedLocation, '/accounts');
        expect(find.text('accounts page'), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('accounts without transactions prompt quick-add', (
      tester,
    ) async {
      final db = openTestDatabase();
      await db.accountsDao.createAccount(
        name: 'Cash',
        type: AccountType.cash,
        currencyCode: 'USD',
      );
      await _pumpScreen(tester, db);
      try {
        expect(find.text('No transactions yet'), findsOneWidget);
        await tester.tap(find.byKey(const Key('dashNoTransactionsCta')));
        await tester.pumpAndSettle();
        expect(find.byType(QuickAddSheet), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('adding a transaction updates the summary live', (
      tester,
    ) async {
      final db = openTestDatabase();
      final seed = await _seed(db);
      await _pumpScreen(tester, db);
      try {
        expect(_totalText(tester, 'expenses'), r'$10.00');

        await db.transactionsDao.createTransaction(
          type: TransactionType.expense,
          amountMinor: 2500,
          currencyCode: 'USD',
          accountId: seed.accountId,
          occurredAt: dateOnly(DateTime.now()),
        );
        await tester.pumpAndSettle();

        expect(_totalText(tester, 'expenses'), r'$35.00');
        expect(_totalText(tester, 'net'), r'$15.00');
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('privacy toggle masks and restores all amounts', (
      tester,
    ) async {
      final db = openTestDatabase();
      await _seed(db);
      await _pumpScreen(tester, db);
      try {
        expect(_totalText(tester, 'income'), r'$50.00');

        await tester.tap(find.byKey(const Key('privacyToggle')));
        await tester.pumpAndSettle();

        expect(_totalText(tester, 'income'), '•••');
        expect(_totalText(tester, 'expenses'), '•••');
        expect(_totalText(tester, 'net'), '•••');

        await tester.tap(find.byKey(const Key('privacyToggle')));
        await tester.pumpAndSettle();

        expect(_totalText(tester, 'income'), r'$50.00');
        expect(_totalText(tester, 'expenses'), r'$10.00');
        expect(_totalText(tester, 'net'), r'$40.00');
      } finally {
        await _closeDatabase(tester, db);
      }
    });
  });
}
