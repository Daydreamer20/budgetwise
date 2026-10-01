import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/budgets.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/money/money.dart';
import 'package:budgetwise/core/money/money_format.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/budgets/data/budget_service.dart';
import 'package:budgetwise/features/budgets/presentation/budget_editor_sheet.dart';
import 'package:budgetwise/features/dashboard/dashboard_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../core/database/test_database.dart';

/// A deterministic 30-day custom period: 9 days already elapsed (today is
/// day 10), 20 days remaining. Computed with plain date arithmetic — the
/// test's expected figures never call the code under test.
({DateTime start, DateTime end, int daysLeft}) _customPeriod() {
  final today = dateOnly(DateTime.now());
  final start = DateTime(today.year, today.month, today.day - 9);
  final end = DateTime(today.year, today.month, today.day + 20);
  return (start: start, end: end, daysLeft: end.difference(today).inDays);
}

Future<String> _createBudget(
  AppDatabase db, {
  required String name,
  required int amountMinor,
  required String currencyCode,
  String? categoryId,
}) async {
  final period = _customPeriod();
  return await BudgetService(db).createBudget(
    BudgetDraft(
      name: name,
      scope: categoryId == null ? BudgetScope.overall : BudgetScope.category,
      amountMinor: amountMinor,
      currencyCode: currencyCode,
      periodType: BudgetPeriodType.custom,
      anchorStartDate: period.start,
      customEndDate: period.end,
      allocations: categoryId == null
          ? const <BudgetAllocationDraft>[]
          : [
              BudgetAllocationDraft(
                categoryId: categoryId,
                allocatedMinor: amountMinor,
              ),
            ],
    ),
  );
}

Future<void> _expense(
  AppDatabase db, {
  required String accountId,
  required int amountMinor,
  required String currencyCode,
  String? categoryId,
}) {
  return db.transactionsDao.createTransaction(
    type: TransactionType.expense,
    amountMinor: amountMinor,
    currencyCode: currencyCode,
    accountId: accountId,
    occurredAt: dateOnly(DateTime.now()),
    categoryId: categoryId,
  );
}

/// Pumps [DashboardScreen] on an in-memory database inside a test router.
///
/// '/budgets' and '/budgets/:id' are markers so the card's navigation can
/// be asserted without pumping the real budgets screens.
Future<(AppDatabase, GoRouter)> _pumpScreen(
  WidgetTester tester,
  AppDatabase db,
) async {
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(path: '/', builder: (context, state) => const DashboardScreen()),
      GoRoute(
        path: '/budgets',
        builder: (context, state) => const Text('budgets page'),
      ),
      GoRoute(
        path: '/budgets/:id',
        builder: (context, state) =>
            Text('budget detail ${state.pathParameters['id']}'),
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

/// Reads the amount text of a safe-to-spend row for [currencyCode].
String _safeToSpendText(WidgetTester tester, String currencyCode) {
  final row = find.byKey(Key('dashSafeToSpend-$currencyCode'));
  final texts = find.descendant(of: row, matching: find.byType(Text));
  return tester.widget<Text>(texts.at(1)).data!;
}

/// Vertical center of a dashboard budget row, for asserting risk order.
double _rowDy(WidgetTester tester, String budgetId) =>
    tester.getCenter(find.byKey(Key('dashBudgetRow-$budgetId'))).dy;

void main() {
  group('DashboardScreen budget card', () {
    testWidgets('shows top 3 budgets in risk order', (tester) async {
      final db = openTestDatabase();
      final accountId = await db.accountsDao.createAccount(
        name: 'Cash',
        type: AccountType.cash,
        currencyCode: 'USD',
      );
      // One category per budget so each budget sees different spend.
      Future<String> category(String name) => db.categoriesDao.createCategory(
        name: name,
        kind: CategoryKind.expense,
      );
      final catOver = await category('CatOver');
      final catWarn = await category('CatWarn');
      final catHigh = await category('CatHigh');
      final catLow = await category('CatLow');
      final overId = await _createBudget(
        db,
        name: 'Over budget',
        amountMinor: 10000,
        currencyCode: 'USD',
        categoryId: catOver,
      );
      final warnId = await _createBudget(
        db,
        name: 'Warning budget',
        amountMinor: 100000,
        currencyCode: 'USD',
        categoryId: catWarn,
      );
      final highId = await _createBudget(
        db,
        name: 'Busy budget',
        amountMinor: 100000,
        currencyCode: 'USD',
        categoryId: catHigh,
      );
      final lowId = await _createBudget(
        db,
        name: 'Quiet budget',
        amountMinor: 100000,
        currencyCode: 'USD',
        categoryId: catLow,
      );
      await _expense(
        db,
        accountId: accountId,
        amountMinor: 15000,
        currencyCode: 'USD',
        categoryId: catOver,
      );
      await _expense(
        db,
        accountId: accountId,
        amountMinor: 85000,
        currencyCode: 'USD',
        categoryId: catWarn,
      );
      await _expense(
        db,
        accountId: accountId,
        amountMinor: 30000,
        currencyCode: 'USD',
        categoryId: catHigh,
      );
      await _expense(
        db,
        accountId: accountId,
        amountMinor: 10000,
        currencyCode: 'USD',
        categoryId: catLow,
      );

      await _pumpScreen(tester, db);
      try {
        expect(find.byKey(const Key('dashBudgetsCard')), findsOneWidget);
        // Risk order: over (150%) → warning (85%) → on-track 30%;
        // the on-track 10% budget is cut off (top 3 only).
        expect(find.byKey(Key('dashBudgetRow-$overId')), findsOneWidget);
        expect(find.byKey(Key('dashBudgetRow-$warnId')), findsOneWidget);
        expect(find.byKey(Key('dashBudgetRow-$highId')), findsOneWidget);
        expect(find.byKey(Key('dashBudgetRow-$lowId')), findsNothing);
        expect(_rowDy(tester, overId) < _rowDy(tester, warnId), isTrue);
        expect(_rowDy(tester, warnId) < _rowDy(tester, highId), isTrue);
        expect(find.text('150%'), findsOneWidget);
        expect(find.text('85%'), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('safe-to-spend-today matches the documented formula', (
      tester,
    ) async {
      final db = openTestDatabase();
      final usdAccountId = await db.accountsDao.createAccount(
        name: 'Cash',
        type: AccountType.cash,
        currencyCode: 'USD',
      );
      final phpAccountId = await db.accountsDao.createAccount(
        name: 'Wallet',
        type: AccountType.cash,
        currencyCode: 'PHP',
      );
      final daysLeft = _customPeriod().daysLeft;
      expect(daysLeft, 20);
      await _createBudget(
        db,
        name: 'USD budget',
        amountMinor: 30000,
        currencyCode: 'USD',
      );
      await _createBudget(
        db,
        name: 'USD over budget',
        amountMinor: 5000,
        currencyCode: 'USD',
      );
      await _createBudget(
        db,
        name: 'PHP budget',
        amountMinor: 5000,
        currencyCode: 'PHP',
      );
      await _expense(
        db,
        accountId: usdAccountId,
        amountMinor: 10000,
        currencyCode: 'USD',
      );
      await _expense(
        db,
        accountId: phpAccountId,
        amountMinor: 1000,
        currencyCode: 'PHP',
      );

      await _pumpScreen(tester, db);
      try {
        // Independent recomputation of the documented formula:
        // sum over eligible budgets of max(remaining, 0) ~/ daysLeft.
        int perDay(int amount, int spent) =>
            (amount - spent < 0 ? 0 : amount - spent) ~/ daysLeft;
        final expectedUsd = perDay(30000, 10000) + perDay(5000, 10000);
        final expectedPhp = perDay(5000, 1000);
        expect(expectedUsd, 1000);
        expect(expectedPhp, 200);

        String expected(int minor, String code) => formatMoney(
          Money(minorUnits: minor, currencyCode: code),
          locale: 'en_US',
        );
        expect(_safeToSpendText(tester, 'USD'), expected(expectedUsd, 'USD'));
        expect(_safeToSpendText(tester, 'PHP'), expected(expectedPhp, 'PHP'));
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('adding an expense updates the card live', (tester) async {
      final db = openTestDatabase();
      final accountId = await db.accountsDao.createAccount(
        name: 'Cash',
        type: AccountType.cash,
        currencyCode: 'USD',
      );
      final daysLeft = _customPeriod().daysLeft;
      await _createBudget(
        db,
        name: 'USD budget',
        amountMinor: 30000,
        currencyCode: 'USD',
      );
      await _expense(
        db,
        accountId: accountId,
        amountMinor: 10000,
        currencyCode: 'USD',
      );

      await _pumpScreen(tester, db);
      try {
        String expected(int minor) => formatMoney(
          Money(minorUnits: minor, currencyCode: 'USD'),
          locale: 'en_US',
        );
        expect(_safeToSpendText(tester, 'USD'), expected(20000 ~/ daysLeft));

        await _expense(
          db,
          accountId: accountId,
          amountMinor: 4000,
          currencyCode: 'USD',
        );
        await tester.pumpAndSettle();

        expect(_safeToSpendText(tester, 'USD'), expected(16000 ~/ daysLeft));
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('no budgets shows empty state with working CTA', (
      tester,
    ) async {
      final db = openTestDatabase();
      final accountId = await db.accountsDao.createAccount(
        name: 'Cash',
        type: AccountType.cash,
        currencyCode: 'USD',
      );
      await _expense(
        db,
        accountId: accountId,
        amountMinor: 1000,
        currencyCode: 'USD',
      );

      await _pumpScreen(tester, db);
      try {
        expect(find.byKey(const Key('dashBudgetsCard')), findsNothing);
        expect(find.text('No budgets yet'), findsOneWidget);

        await tester.tap(find.byKey(const Key('dashNoBudgetsCta')));
        await tester.pumpAndSettle();
        expect(find.byType(BudgetEditorSheet), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('see-all navigates; tapping a row opens the budget', (
      tester,
    ) async {
      final db = openTestDatabase();
      final accountId = await db.accountsDao.createAccount(
        name: 'Cash',
        type: AccountType.cash,
        currencyCode: 'USD',
      );
      final budgetId = await _createBudget(
        db,
        name: 'USD budget',
        amountMinor: 30000,
        currencyCode: 'USD',
      );
      await _expense(
        db,
        accountId: accountId,
        amountMinor: 1000,
        currencyCode: 'USD',
      );

      final (_, router) = await _pumpScreen(tester, db);
      try {
        await tester.tap(find.byKey(const Key('dashBudgetsSeeAll')));
        await tester.pumpAndSettle();
        expect(router.state.matchedLocation, '/budgets');
        expect(find.text('budgets page'), findsOneWidget);

        router.go('/');
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(Key('dashBudgetRow-$budgetId')));
        await tester.pumpAndSettle();
        expect(router.state.matchedLocation, '/budgets/$budgetId');
        expect(find.text('budget detail $budgetId'), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });
  });
}
