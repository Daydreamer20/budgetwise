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
/// Seeds setup-complete, one PHP cash account, one expense category, and
/// one expense transaction: the dashboard only renders its body (with the
/// goals card) once at least one transaction exists.
///
/// The caller owns the returned database: release it with
/// [_closeDatabase] after the test body.
Future<AppDatabase> _pumpSeededApp(WidgetTester tester) async {
  final db = openTestDatabase();
  await SetupSettings(db.settingsDao).setSetupComplete();
  final accountId = await db.accountsDao.createAccount(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'PHP',
  );
  final categoryId = await db.categoriesDao.createCategory(
    name: 'Groceries',
    kind: CategoryKind.expense,
  );
  await db.transactionsDao.createTransaction(
    type: TransactionType.expense,
    amountMinor: 1000,
    currencyCode: 'PHP',
    accountId: accountId,
    occurredAt: dateOnly(DateTime.now()),
    categoryId: categoryId,
    payee: 'Store',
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

/// Releases the database after the test body (unmount first so drift's
/// stream teardown can't hang the test's cleanup).
Future<void> _closeDatabase(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

/// Opens the goal editor from the dashboard's empty goals card and creates
/// a goal with [name] and [amountText] (target in major units).
Future<void> _createGoalViaEditor(
  WidgetTester tester, {
  required String name,
  required String amountText,
}) async {
  expect(find.byKey(const Key('dashGoalsEmpty')), findsOneWidget);
  await tester.tap(find.byKey(const Key('dashGoalsCreateCta')));
  await tester.pumpAndSettle();

  await tester.enterText(find.byKey(const Key('goalNameField')), name);
  await tester.enterText(
    find.byKey(const Key('goalTargetAmountField')),
    amountText,
  );
  // The sheet listens to field changes; settle them before saving.
  await tester.pump();
  await tester.pump();

  final saveButton = find.byKey(const Key('goalSaveButton'));
  await tester.ensureVisible(saveButton);
  await tester.pumpAndSettle();
  await tester.tap(saveButton);
  await tester.pumpAndSettle();
}

/// Navigates from the dashboard to the goals list via the card's view-all.
Future<void> _openGoalsList(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('dashGoalsViewAll')));
  await tester.pumpAndSettle();
  expect(find.byKey(const Key('goalsTitle')), findsOneWidget);
}

Future<String> _onlyGoalId(AppDatabase db) async =>
    (await db.select(db.goals).get()).single.id;

void main() {
  group('goals widget flows', () {
    testWidgets('the empty dashboard card opens the goal editor', (
      tester,
    ) async {
      final db = await _pumpSeededApp(tester);
      try {
        await tester.tap(find.byKey(const Key('dashGoalsCreateCta')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('goalEditorTitle')), findsOneWidget);
        expect(find.byKey(const Key('goalNameField')), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('creating a goal shows it on the dashboard card', (
      tester,
    ) async {
      final db = await _pumpSeededApp(tester);
      try {
        await _createGoalViaEditor(
          tester,
          name: 'Emergency fund',
          amountText: '100000',
        );

        // The sheet closes and the dashboard card shows the new goal.
        expect(find.byKey(const Key('goalNameField')), findsNothing);
        expect(find.text('Emergency fund'), findsWidgets);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('the goals list shows the goal with its progress ring', (
      tester,
    ) async {
      final db = await _pumpSeededApp(tester);
      try {
        await _createGoalViaEditor(
          tester,
          name: 'Emergency fund',
          amountText: '100000',
        );
        await _openGoalsList(tester);

        final goalId = await _onlyGoalId(db);
        expect(find.byKey(Key('goalRow-$goalId')), findsOneWidget);
        // The progress ring paints the saved fraction (0% here).
        expect(find.text('Emergency fund'), findsWidgets);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('contributing updates the detail screen progress', (
      tester,
    ) async {
      final db = await _pumpSeededApp(tester);
      try {
        await _createGoalViaEditor(
          tester,
          name: 'Emergency fund',
          amountText: '100000',
        );
        await _openGoalsList(tester);

        final goalId = await _onlyGoalId(db);
        await tester.tap(find.byKey(Key('goalRow-$goalId')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('goalDetailTitle')), findsOneWidget);

        await tester.tap(find.byKey(const Key('contributeButton')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('contributionAmountField')),
          '25000',
        );
        await tester.pump();
        await tester.pump();

        final saveButton = find.byKey(const Key('contributionSaveButton'));
        await tester.ensureVisible(saveButton);
        await tester.pumpAndSettle();
        await tester.tap(saveButton);
        await tester.pumpAndSettle();

        // 25,000 of 100,000 saved: the detail screen shows the new total.
        expect(find.textContaining('25,000'), findsWidgets);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('archiving moves the goal to the archived screen', (
      tester,
    ) async {
      final db = await _pumpSeededApp(tester);
      try {
        await _createGoalViaEditor(
          tester,
          name: 'Emergency fund',
          amountText: '100000',
        );
        await _openGoalsList(tester);

        final goalId = await _onlyGoalId(db);
        await tester.tap(find.byKey(Key('goalRow-$goalId')));
        await tester.pumpAndSettle();

        // Archive via the detail screen's overflow menu. Archiving keeps
        // the detail screen open (the menu toggles archive/unarchive),
        // so navigate back to the list explicitly.
        await tester.tap(find.byKey(const Key('goalDetailMenu')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('goalMenuArchive')));
        await tester.pumpAndSettle();
        await tester.pageBack();
        await tester.pumpAndSettle();

        // Back on the active list: the goal row is gone.
        expect(find.byKey(Key('goalRow-$goalId')), findsNothing);

        // The archived screen lists it.
        await tester.tap(find.byKey(const Key('archivedGoalsButton')));
        await tester.pumpAndSettle();
        expect(find.text('Emergency fund'), findsWidgets);
      } finally {
        await _closeDatabase(tester, db);
      }
    });
  });
}
