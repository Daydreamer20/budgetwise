import 'package:budgetwise/app.dart';
import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/budgets.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/budgets/data/budget_service.dart';
import 'package:budgetwise/features/budgets/domain/budget_periods.dart';
import 'package:budgetwise/features/setup/data/setup_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// Pumps the full app on a seeded in-memory database and returns it.
///
/// The caller owns the returned database: close it after unmounting the
/// widget tree.
Future<AppDatabase> _pumpSeededApp(WidgetTester tester) async {
  final db = openTestDatabase();
  await SetupSettings(db.settingsDao).setSetupComplete();
  await db.accountsDao.createAccount(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'USD',
  );
  await db.categoriesDao.createCategory(
    name: 'Groceries',
    kind: CategoryKind.expense,
  );
  await db.categoriesDao.createCategory(
    name: 'Dining',
    kind: CategoryKind.expense,
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: const BudgetWiseApp(),
    ),
  );
  await tester.pumpAndSettle();
  return db;
}

Future<String> _categoryId(AppDatabase db, String name) async {
  return (await (db.select(
    db.categories,
  )..where((c) => c.name.equals(name))).get()).single.id;
}

/// Creates a monthly group budget (Groceries $100, Dining $200) anchored
/// today, and seeds expenses: $120 Groceries + $50 Dining in the current
/// period, $30 Groceries in the previous period. Returns the budget id.
Future<String> _seedBudgetAndExpenses(AppDatabase db) async {
  final today = dateOnly(DateTime.now());
  final budgetId = await BudgetService(db).createBudget(
    BudgetDraft(
      name: 'Food',
      scope: BudgetScope.group,
      amountMinor: 30000,
      currencyCode: 'USD',
      periodType: BudgetPeriodType.monthly,
      anchorStartDate: today,
      allocations: [
        BudgetAllocationDraft(
          categoryId: await _categoryId(db, 'Groceries'),
          allocatedMinor: 10000,
        ),
        BudgetAllocationDraft(
          categoryId: await _categoryId(db, 'Dining'),
          allocatedMinor: 20000,
        ),
      ],
    ),
  );
  final accountId = (await db.select(db.accounts).get()).single.id;
  Future<void> expense(int amountMinor, String category, DateTime at) async {
    await db.transactionsDao.createTransaction(
      type: TransactionType.expense,
      amountMinor: amountMinor,
      currencyCode: 'USD',
      accountId: accountId,
      occurredAt: at,
      categoryId: await _categoryId(db, category),
    );
  }

  await expense(12000, 'Groceries', today);
  await expense(5000, 'Dining', today);
  final previous = previousBudgetPeriod(
    BudgetPeriodInput(
      periodType: BudgetPeriodType.monthly,
      anchorStartDate: today,
    ),
  );
  await expense(3000, 'Groceries', previous.start);
  return budgetId;
}

/// Opens the report from the budgets list via the detail screen's menu.
Future<void> _openReport(WidgetTester tester, String budgetId) async {
  await tester.tap(find.text('Budgets'));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key('budgetRow-$budgetId')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('budgetMenu')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Budget vs actual'));
  await tester.pumpAndSettle();
}

Finder _inTable(String text) =>
    find.descendant(of: find.byType(DataTable), matching: find.text(text));

Future<void> _unmount(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(Container());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

void main() {
  group('BudgetReportScreen', () {
    testWidgets('opens from the budget detail menu and shows budgeted, actual, '
        'variance, and percent per category with a totals row', (tester) async {
      final db = await _pumpSeededApp(tester);
      try {
        final budgetId = await _seedBudgetAndExpenses(db);
        await _openReport(tester, budgetId);

        expect(find.byType(DataTable), findsOneWidget);
        // Groceries: budgeted $100, actual $120, variance -$20, 120%.
        expect(_inTable('Groceries'), findsOneWidget);
        expect(_inTable(r'$100.00'), findsOneWidget);
        expect(_inTable(r'$120.00'), findsOneWidget);
        expect(_inTable(r'-$20.00'), findsOneWidget);
        expect(_inTable('120%'), findsOneWidget);
        // Dining: budgeted $200, actual $50, variance $150, 25%.
        expect(_inTable('Dining'), findsOneWidget);
        expect(_inTable(r'$200.00'), findsOneWidget);
        expect(_inTable(r'$50.00'), findsOneWidget);
        expect(_inTable(r'$150.00'), findsOneWidget);
        expect(_inTable('25%'), findsOneWidget);
        // Totals: $300 budgeted, $170 actual, $130 variance, 57%.
        expect(
          find.descendant(
            of: find.byType(DataTable),
            matching: find.byKey(const Key('reportTotalRow')),
          ),
          findsOneWidget,
        );
        expect(_inTable(r'$300.00'), findsOneWidget);
        expect(_inTable(r'$170.00'), findsOneWidget);
        expect(_inTable(r'$130.00'), findsOneWidget);
        expect(_inTable('57%'), findsOneWidget);
      } finally {
        await _unmount(tester, db);
      }
    });

    testWidgets('switching periods shows that period\u2019s values', (
      tester,
    ) async {
      final db = await _pumpSeededApp(tester);
      try {
        final budgetId = await _seedBudgetAndExpenses(db);
        await _openReport(tester, budgetId);

        // Displayed periods are oldest -> newest; the current period is
        // the last chip (index 5), the previous one is index 4.
        await tester.tap(find.byKey(const Key('reportPeriod-4')));
        await tester.pumpAndSettle();

        // Previous period: Groceries $30 actual on a $100 budget.
        // ($30.00 appears twice: the Groceries row and the totals row.)
        expect(_inTable(r'$30.00'), findsNWidgets(2));
        expect(_inTable(r'$70.00'), findsOneWidget); // variance
        expect(_inTable('30%'), findsOneWidget);
        // Dining had no spend there: still listed with $0 actual.
        expect(_inTable('Dining'), findsOneWidget);
        expect(_inTable(r'$0.00'), findsOneWidget);
        // Totals: $300 budgeted, $30 actual.
        expect(_inTable(r'$300.00'), findsOneWidget);
        expect(_inTable(r'$270.00'), findsOneWidget); // total variance

        // Back to the current period restores its numbers.
        await tester.tap(find.byKey(const Key('reportPeriod-5')));
        await tester.pumpAndSettle();
        expect(_inTable(r'$120.00'), findsOneWidget);
        expect(_inTable('120%'), findsOneWidget);
      } finally {
        await _unmount(tester, db);
      }
    });
  });
}
