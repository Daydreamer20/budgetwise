import 'package:budgetwise/app.dart';
import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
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
  await tester.pumpWidget(
    ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: const BudgetWiseApp(),
    ),
  );
  await tester.pumpAndSettle();
  return db;
}

/// Navigates to the budgets tab and creates a budget through the editor
/// sheet with [name], [amountText], and an alert [thresholdText].
Future<void> _createBudgetViaEditor(
  WidgetTester tester, {
  required String name,
  required String amountText,
  required String thresholdText,
}) async {
  await tester.tap(find.text('Budgets'));
  await tester.pumpAndSettle();

  await tester.tap(find.byKey(const Key('addBudgetButton')));
  await tester.pumpAndSettle();

  await tester.enterText(find.byKey(const Key('budgetNameField')), name);
  await tester.enterText(
    find.byKey(const Key('budgetAmountField')),
    amountText,
  );
  // The sheet listens to field changes; settle them before saving.
  await tester.pump();
  await tester.pump();

  final thresholdField = find.byKey(const Key('budgetAlertThresholdField'));
  await tester.ensureVisible(thresholdField);
  await tester.enterText(thresholdField, thresholdText);
  await tester.pump();
  await tester.pump();

  final saveButton = find.byKey(const Key('budgetSaveButton'));
  await tester.ensureVisible(saveButton);
  await tester.pumpAndSettle();
  await tester.tap(saveButton);
  await tester.pumpAndSettle();
}

/// Inserts one USD expense of [amountMinor] for [categoryName] today.
Future<void> _insertExpense(
  AppDatabase db,
  int amountMinor,
  String categoryName,
) async {
  final accountId = (await db.select(db.accounts).get()).single.id;
  final categoryId = (await (db.select(
    db.categories,
  )..where((c) => c.name.equals(categoryName))).get()).single.id;
  await db.transactionsDao.createTransaction(
    type: TransactionType.expense,
    amountMinor: amountMinor,
    currencyCode: 'USD',
    accountId: accountId,
    occurredAt: dateOnly(DateTime.now()),
    categoryId: categoryId,
  );
}

Future<void> _unmount(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(Container());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

void main() {
  group('ThresholdBanner', () {
    testWidgets(
      'crossing a threshold shows the banner; dismiss acknowledges it; '
      'a later expense does not re-fire',
      (tester) async {
        final db = await _pumpSeededApp(tester);
        try {
          await _createBudgetViaEditor(
            tester,
            name: 'Groceries',
            amountText: '500',
            thresholdText: '0.8',
          );

          // At 0% nothing has crossed: no banner.
          expect(find.byKey(const Key('thresholdBanner')), findsNothing);

          // $400 of $500 -> exactly 80%: the threshold fires.
          await _insertExpense(db, 40000, 'Groceries');
          await tester.pumpAndSettle();

          expect(find.byKey(const Key('thresholdBanner')), findsOneWidget);
          expect(find.text("Budget 'Groceries' reached 80%"), findsOneWidget);

          // Dismissing acknowledges the event: the banner goes away.
          await tester.tap(find.byKey(const Key('thresholdBannerDismiss')));
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('thresholdBanner')), findsNothing);

          // 80% already fired this period: another expense re-fires
          // nothing.
          await _insertExpense(db, 5000, 'Groceries');
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('thresholdBanner')), findsNothing);
        } finally {
          await _unmount(tester, db);
        }
      },
    );
  });
}
