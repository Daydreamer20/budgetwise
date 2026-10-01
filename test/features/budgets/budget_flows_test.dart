import 'package:budgetwise/app.dart';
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
import 'package:budgetwise/features/setup/data/setup_settings.dart';
import 'package:budgetwise/features/transactions/presentation/quick_add_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import '../../core/database/test_database.dart';

/// Cross-screen budget flows that the per-screen tests don't cover.
///
/// Task 3 covers "create budget via editor → add expense → live bar update"
/// and "over-budget visual state" on the budgets screen; Task 4 covers the
/// dashboard card in isolation; Task 6 covers monthly copy-to-next and the
/// one-time "use as template" flow. These tests fill the gaps between them:
/// an end-to-end category-scoped budget through the real quick-add sheet,
/// an over-budget expense added through the UI with no thresholds
/// configured (banner must stay quiet), the dashboard card + safe-to-spend
/// reacting to a UI-added expense, and copy-to-next on a weekly budget.

/// Seeds setup-complete, one USD cash account, and one expense category.
/// Returns the account id.
Future<String> _seedBasics(AppDatabase db) async {
  await SetupSettings(db.settingsDao).setSetupComplete();
  final accountId = await db.accountsDao.createAccount(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'USD',
  );
  await db.categoriesDao.createCategory(
    name: 'Groceries',
    kind: CategoryKind.expense,
  );
  return accountId;
}

/// Pumps the full app on [db] (the caller owns the database).
Future<void> _pumpApp(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: const BudgetWiseApp(),
    ),
  );
  await tester.pumpAndSettle();
}

/// Releases the database after the test body (unmount first so drift's
/// stream teardown can't hang fake-async cleanup).
Future<void> _unmount(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(Container());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

/// Returns the id of the category named [name] (one-shot read).
Future<String> _categoryId(AppDatabase db, String name) async {
  final rows = await (db.select(
    db.categories,
  )..where((c) => c.name.equals(name))).get();
  return rows.single.id;
}

/// Opens the quick-add sheet from the shell's center Add destination.
Future<void> _openQuickAdd(WidgetTester tester) async {
  await tester.tap(find.text('Add'));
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

/// Picks the 'Groceries' category from the quick-add category dialog.
Future<void> _pickGroceriesCategory(WidgetTester tester) async {
  final row = find.byKey(const Key('quickAddCategoryRow'));
  await tester.ensureVisible(row);
  await tester.pumpAndSettle();
  await tester.tap(row);
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(SimpleDialogOption, 'Groceries'));
  await tester.pumpAndSettle();
}

/// Saves the quick-add sheet, scrolling the button into view first.
Future<void> _tapQuickAddSave(WidgetTester tester) async {
  final save = find.byKey(const Key('quickAddSave'));
  await tester.ensureVisible(save);
  await tester.pumpAndSettle();
  await tester.tap(save);
  await tester.pumpAndSettle();
}

/// Reads the amount text of a dashboard safe-to-spend row.
String _safeToSpendText(WidgetTester tester, String currencyCode) {
  final row = find.byKey(Key('dashSafeToSpend-$currencyCode'));
  final texts = find.descendant(of: row, matching: find.byType(Text));
  return tester.widget<Text>(texts.at(1)).data!;
}

void main() {
  group('budget flows', () {
    testWidgets('category-scoped budget: create via editor, add expense via '
        'quick-add, progress and remaining update with exact numbers', (
      tester,
    ) async {
      final db = openTestDatabase();
      await _seedBasics(db);
      final groceriesId = await _categoryId(db, 'Groceries');
      await _pumpApp(tester, db);
      try {
        // Create a $500 category-scoped budget through the editor.
        await tester.tap(find.text('Budgets'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('addBudgetButton')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('budgetNameField')),
          'Groceries',
        );
        await tester.enterText(
          find.byKey(const Key('budgetAmountField')),
          '500',
        );
        await tester.pump();
        await tester.pump();

        await tester.ensureVisible(find.text('One category'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('One category'));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('budgetAllocationCategory-0')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(Key('budgetCategoryOption-$groceriesId')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('budgetAllocationAmount-0')),
          '500',
        );
        await tester.pump();
        await tester.pump();

        final saveButton = find.byKey(const Key('budgetSaveButton'));
        await tester.ensureVisible(saveButton);
        await tester.pumpAndSettle();
        await tester.tap(saveButton);
        await tester.pumpAndSettle();

        final budgetId = (await db.budgetsDao.getBudgets()).single.id;
        final row = find.byKey(Key('budgetRow-$budgetId'));
        expect(row, findsOneWidget);
        expect(find.text('0%'), findsOneWidget);
        expect(
          find.descendant(of: row, matching: find.text(r'$0.00 of $500.00')),
          findsOneWidget,
        );

        // Add a $100 Groceries expense through the real quick-add sheet.
        await _openQuickAdd(tester);
        await _enterDigits(tester, '10000');
        await _pickGroceriesCategory(tester);
        await _tapQuickAddSave(tester);

        // Back on the budgets tab: exact progress, not just presence.
        expect(find.byType(QuickAddSheet), findsNothing);
        expect(
          find.descendant(of: row, matching: find.text('20%')),
          findsOneWidget,
        );
        expect(find.text('0%'), findsNothing);
        expect(
          find.descendant(of: row, matching: find.text(r'$100.00 of $500.00')),
          findsOneWidget,
        );

        // A second expense updates the same row live again.
        await _openQuickAdd(tester);
        await _enterDigits(tester, '5000');
        await _pickGroceriesCategory(tester);
        await _tapQuickAddSave(tester);

        expect(
          find.descendant(of: row, matching: find.text('30%')),
          findsOneWidget,
        );
        expect(find.text('20%'), findsNothing);
        expect(
          find.descendant(of: row, matching: find.text(r'$150.00 of $500.00')),
          findsOneWidget,
        );
      } finally {
        await _unmount(tester, db);
      }
    });

    testWidgets(
      'over-budget via a UI-added expense shows the over state and the '
      'threshold banner stays quiet when no thresholds are configured',
      (tester) async {
        final db = openTestDatabase();
        await _seedBasics(db);
        final budgetId = await BudgetService(db).createBudget(
          BudgetDraft(
            name: 'Groceries',
            scope: BudgetScope.overall,
            amountMinor: 5000,
            currencyCode: 'USD',
            periodType: BudgetPeriodType.monthly,
            anchorStartDate: dateOnly(DateTime.now()),
          ),
        );
        await _pumpApp(tester, db);
        try {
          await tester.tap(find.text('Budgets'));
          await tester.pumpAndSettle();
          expect(find.text('0%'), findsOneWidget);

          // A $75 expense on a $50 budget, added through the quick-add UI.
          await _openQuickAdd(tester);
          await _enterDigits(tester, '7500');
          await _pickGroceriesCategory(tester);
          await _tapQuickAddSave(tester);

          final row = find.byKey(Key('budgetRow-$budgetId'));
          expect(
            find.descendant(of: row, matching: find.text('150%')),
            findsOneWidget,
          );
          expect(
            find.descendant(of: row, matching: find.text('Over budget')),
            findsOneWidget,
          );

          final fillFinder = find.byKey(const Key('budgetBarFill'));
          expect(fillFinder, findsOneWidget);
          final fill = tester.widget<Container>(fillFinder);
          final theme = Theme.of(tester.element(fillFinder));
          expect(
            (fill.decoration! as BoxDecoration).color,
            theme.colorScheme.error,
          );

          // No thresholds were configured: no banner may appear.
          expect(find.byKey(const Key('thresholdBanner')), findsNothing);
        } finally {
          await _unmount(tester, db);
        }
      },
    );

    testWidgets(
      'dashboard card: a UI-added expense puts the budget in the top-3 '
      'and safe-to-spend drops by the independently computed amount',
      (tester) async {
        final db = openTestDatabase();
        final accountId = await _seedBasics(db);
        final groceriesCatId = await _categoryId(db, 'Groceries');
        final today = dateOnly(DateTime.now());
        // The dashboard only builds its body (including the budget card)
        // once a recent transaction exists, so seed one in the previous
        // month: outside every budget's current period, it counts for
        // nothing but makes the card render before the UI-added expense.
        await db.transactionsDao.createTransaction(
          type: TransactionType.expense,
          amountMinor: 2500,
          currencyCode: 'USD',
          accountId: accountId,
          occurredAt: DateTime(today.year, today.month - 1),
          categoryId: groceriesCatId,
        );
        final service = BudgetService(db);
        Future<String> seed(String name, int amountMinor) =>
            service.createBudget(
              BudgetDraft(
                name: name,
                scope: BudgetScope.overall,
                amountMinor: amountMinor,
                currencyCode: 'USD',
                periodType: BudgetPeriodType.monthly,
                anchorStartDate: today,
              ),
            );
        final groceriesId = await seed('Groceries', 30000);
        final diningId = await seed('Dining', 50000);
        final travelId = await seed('Travel', 100000);
        final giftsId = await seed('Gifts', 200000);
        await _pumpApp(tester, db);
        try {
          // Days remaining counts the days strictly after today: the inclusive
          // period end (last day of the calendar month under the default
          // month-start-day of 1) minus today. Plain date arithmetic, never
          // the period helpers under test.
          final periodEnd = DateTime(today.year, today.month + 1, 0);
          final daysLeft = periodEnd.difference(today).inDays;
          int perDay(int amount, int spent) =>
              (amount - spent < 0 ? 0 : amount - spent) ~/ daysLeft;
          String expectedText(int minor) => formatMoney(
            Money(minorUnits: minor, currencyCode: 'USD'),
            locale: 'en_US',
          );

          expect(find.byKey(const Key('dashBudgetsCard')), findsOneWidget);
          expect(find.byKey(Key('dashBudgetRow-$groceriesId')), findsOneWidget);
          final expectedBefore =
              perDay(30000, 0) +
              perDay(50000, 0) +
              perDay(100000, 0) +
              perDay(200000, 0);
          expect(_safeToSpendText(tester, 'USD'), expectedText(expectedBefore));

          // A $100 expense through the quick-add sheet counts for every
          // overall USD budget.
          await _openQuickAdd(tester);
          await _enterDigits(tester, '10000');
          await _pickGroceriesCategory(tester);
          await _tapQuickAddSave(tester);

          // Safe-to-spend drops by exactly the independent expectation.
          final expectedAfter =
              perDay(30000, 10000) +
              perDay(50000, 10000) +
              perDay(100000, 10000) +
              perDay(200000, 10000);
          expect(_safeToSpendText(tester, 'USD'), expectedText(expectedAfter));
          expect(expectedAfter, lessThan(expectedBefore));

          // Risk order 33% → 20% → 10% → 5%: Groceries lands in the top-3
          // with live numbers, the 5% budget is cut off.
          final groceriesRow = find.byKey(Key('dashBudgetRow-$groceriesId'));
          expect(
            find.descendant(of: groceriesRow, matching: find.text('33%')),
            findsOneWidget,
          );
          expect(
            find.descendant(of: groceriesRow, matching: find.text(r'$200.00')),
            findsOneWidget,
          );
          expect(find.byKey(Key('dashBudgetRow-$diningId')), findsOneWidget);
          expect(find.byKey(Key('dashBudgetRow-$travelId')), findsOneWidget);
          expect(find.byKey(Key('dashBudgetRow-$giftsId')), findsNothing);
        } finally {
          await _unmount(tester, db);
        }
      },
    );

    testWidgets('copy to next period on a weekly budget shifts the anchor by '
        'exactly 7 days and leaves the source active', (tester) async {
      final db = openTestDatabase();
      await _seedBasics(db);
      final today = dateOnly(DateTime.now());
      final budgetId = await BudgetService(db).createBudget(
        BudgetDraft(
          name: 'Groceries',
          scope: BudgetScope.overall,
          amountMinor: 50000,
          currencyCode: 'USD',
          periodType: BudgetPeriodType.weekly,
          anchorStartDate: today,
        ),
      );
      await _pumpApp(tester, db);
      try {
        await tester.tap(find.text('Budgets'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(Key('budgetRow-$budgetId')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('budgetMenu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Start next period'));
        await tester.pumpAndSettle();
        expect(find.text('Next period started'), findsOneWidget);

        // The copy shifts the anchor by exactly one week; the source is
        // untouched and still active.
        final budgets = await db.budgetsDao.getBudgets();
        expect(budgets, hasLength(2));
        final source = budgets.singleWhere((b) => b.id == budgetId);
        final copy = budgets.singleWhere((b) => b.id != budgetId);
        expect(source.isActive, isTrue);
        expect(source.anchorStartDate, today);
        expect(copy.isActive, isTrue);
        expect(copy.anchorStartDate, today.add(const Duration(days: 7)));

        // The app navigated to the new budget: its detail header shows
        // next week's explicit range (weekly window: anchor..anchor+6).
        final fmt = DateFormat.MMMd('en');
        final newStart = today.add(const Duration(days: 7));
        final newEnd = today.add(const Duration(days: 13));
        expect(
          tester.widget<Text>(find.byKey(const Key('budgetDetailPeriod'))).data,
          '${fmt.format(newStart)} – ${fmt.format(newEnd)}',
        );
      } finally {
        await _unmount(tester, db);
      }
    });
  });
}
