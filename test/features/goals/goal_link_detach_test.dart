import 'package:budgetwise/app.dart';
import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/debts.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/debts/data/debts_service.dart';
import 'package:budgetwise/features/setup/data/setup_settings.dart';
import 'package:budgetwise/features/transactions/presentation/transaction_detail_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// Seeds setup-complete, one USD cash account, one expense category, and
/// one USD expense transaction (payee 'Store'); returns the database and
/// the transaction id.
Future<(AppDatabase, String)> _pumpSeededApp(WidgetTester tester) async {
  final db = openTestDatabase();
  await SetupSettings(db.settingsDao).setSetupComplete();
  final accountId = await db.accountsDao.createAccount(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'USD',
  );
  final categoryId = await db.categoriesDao.createCategory(
    name: 'Groceries',
    kind: CategoryKind.expense,
  );
  final txId = await db.transactionsDao.createTransaction(
    type: TransactionType.expense,
    amountMinor: 5000,
    currencyCode: 'USD',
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
  return (db, txId);
}

/// Releases the database after the test body (unmount first so drift's
/// stream teardown can't hang the test's cleanup).
Future<void> _closeDatabase(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

/// Creates a goal through the editor and leaves the dashboard showing.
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

/// Opens the goals list and returns the single seeded goal's id.
Future<String> _openGoalsList(WidgetTester tester, AppDatabase db) async {
  await tester.tap(find.byKey(const Key('dashGoalsViewAll')));
  await tester.pumpAndSettle();
  return (await db.select(db.goals).get()).single.id;
}

/// Contributes [amountText] major units through the contribution sheet and
/// links the seeded transaction via the picker.
Future<void> _contributeLinked(
  WidgetTester tester,
  String txId, {
  required String amountText,
}) async {
  await tester.tap(find.byKey(const Key('contributeButton')));
  await tester.pumpAndSettle();

  await tester.enterText(
    find.byKey(const Key('contributionAmountField')),
    amountText,
  );
  await tester.pump();
  await tester.pump();

  final linkButton = find.byKey(const Key('goalLinkTransactionButton'));
  await tester.ensureVisible(linkButton);
  await tester.pumpAndSettle();
  await tester.tap(linkButton);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key('goalLinkTx-$txId')));
  await tester.pumpAndSettle();
  expect(find.byKey(const Key('goalLinkedTransactionRow')), findsOneWidget);

  final saveButton = find.byKey(const Key('contributionSaveButton'));
  await tester.ensureVisible(saveButton);
  await tester.pumpAndSettle();
  await tester.tap(saveButton);
  await tester.pumpAndSettle();
}

/// Opens the seeded transaction's detail sheet from the transactions tab.
Future<void> _openTransactionDetail(WidgetTester tester, String txId) async {
  await tester.tap(find.text('Transactions'));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key('txTile-$txId')));
  await tester.pumpAndSettle();
  expect(find.byKey(const Key('transactionDetailEdit')), findsOneWidget);
}

/// Opens the quick-add sheet in edit mode from the detail sheet.
Future<void> _openTransactionEditor(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('transactionDetailEdit')));
  await tester.pumpAndSettle();
  expect(find.byKey(const Key('quickAddSave')), findsOneWidget);
}

/// Saves the quick-add sheet and dismisses the detail sheet behind it.
Future<void> _saveAndDismissDetail(WidgetTester tester) async {
  final saveButton = find.byKey(const Key('quickAddSave'));
  await tester.ensureVisible(saveButton);
  await tester.pumpAndSettle();
  await tester.tap(saveButton);
  await tester.pumpAndSettle();
  // The edit sheet pops back to the detail sheet; dismiss that via the
  // navigator (pageBack needs a back button, which sheets don't have).
  final detailElement = tester.element(find.byType(TransactionDetailSheet));
  Navigator.of(detailElement).pop();
  await tester.pumpAndSettle();
  expect(find.byType(TransactionDetailSheet), findsNothing);
}

/// Returns to the dashboard branch; its navigation stack (the goal detail)
/// is preserved across the branch switch.
Future<void> _backToGoalDetail(WidgetTester tester) async {
  await tester.tap(find.text('Dashboard'));
  await tester.pumpAndSettle();
  expect(find.byKey(const Key('goalDetailTitle')), findsOneWidget);
}

Future<int> _savedTotal(AppDatabase db, String goalId) async {
  final entries = await db.goalsDao.getContributions(goalId);
  return entries.fold<int>(0, (sum, e) => sum + e.amountMinor);
}

void main() {
  group('goal link detach (acceptance)', () {
    testWidgets('a money-relevant transaction edit detaches the link but keeps '
        'the entry', (tester) async {
      final (db, txId) = await _pumpSeededApp(tester);
      try {
        await _createGoalViaEditor(
          tester,
          name: 'Emergency fund',
          amountText: '100000',
        );
        final goalId = await _openGoalsList(tester, db);
        await tester.tap(find.byKey(Key('goalRow-$goalId')));
        await tester.pumpAndSettle();

        await _contributeLinked(tester, txId, amountText: '25000');

        // The contribution is linked: badge on the row, id in the DB.
        expect(find.text('Linked'), findsWidgets);
        var contribution = (await db.goalsDao.getContributions(goalId)).single;
        expect(contribution.linkedTransactionId, txId);
        expect(contribution.amountMinor, 2500000);

        // Edit the transaction through the UI: expense → income is a
        // money-relevant change.
        await _openTransactionDetail(tester, txId);
        await _openTransactionEditor(tester);
        // Scroll the sheet content up: the type switcher sits low enough to
        // overlap the bottom nav's Add button, and a tap there would also
        // fire the nav (opening a second, create-mode sheet).
        await tester.drag(
          find.byType(SingleChildScrollView).first,
          const Offset(0, -300),
          warnIfMissed: false,
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(SegmentedButton<TransactionType>),
            matching: find.text('Income'),
          ),
        );
        await tester.pumpAndSettle();
        await _saveAndDismissDetail(tester);
        await _backToGoalDetail(tester);

        // The link detaches gracefully: the badge is gone and the
        // entry survives as a manual row with its amount intact.
        contribution = (await db.goalsDao.getContributions(goalId)).single;
        expect(contribution.linkedTransactionId, isNull);
        expect(contribution.amountMinor, 2500000);
        expect(find.text('Linked'), findsNothing);
        // The goal total stays consistent: still $25,000 saved.
        expect(await _savedTotal(db, goalId), 2500000);
        expect(find.textContaining('25,000'), findsWidgets);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('deleting the linked transaction detaches the link but keeps '
        'the entry', (tester) async {
      final (db, txId) = await _pumpSeededApp(tester);
      try {
        await _createGoalViaEditor(
          tester,
          name: 'Emergency fund',
          amountText: '100000',
        );
        final goalId = await _openGoalsList(tester, db);
        await tester.tap(find.byKey(Key('goalRow-$goalId')));
        await tester.pumpAndSettle();

        await _contributeLinked(tester, txId, amountText: '25000');
        expect(
          (await db.goalsDao.getContributions(goalId))
              .single
              .linkedTransactionId,
          txId,
        );

        // Delete the transaction through the detail sheet (soft delete).
        await _openTransactionDetail(tester, txId);
        await tester.tap(find.byKey(const Key('transactionDetailDelete')));
        await tester.pumpAndSettle();
        // Confirm in the dialog (the sheet's own Delete button sits
        // behind it, so scope the finder to the dialog).
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Delete'),
          ),
        );
        await tester.pumpAndSettle();
        // The confirm dialog pops back to the detail sheet; the delete also
        // dismisses the detail sheet, leaving the transactions list.
        expect(find.byType(TransactionDetailSheet), findsNothing);
        await _backToGoalDetail(tester);

        final contribution = (await db.goalsDao.getContributions(goalId))
            .single;
        expect(contribution.linkedTransactionId, isNull);
        expect(contribution.amountMinor, 2500000);
        expect(find.text('Linked'), findsNothing);
        expect(await _savedTotal(db, goalId), 2500000);
        expect(find.textContaining('25,000'), findsWidgets);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('a note-only edit keeps the link', (tester) async {
      final (db, txId) = await _pumpSeededApp(tester);
      try {
        await _createGoalViaEditor(
          tester,
          name: 'Emergency fund',
          amountText: '100000',
        );
        final goalId = await _openGoalsList(tester, db);
        await tester.tap(find.byKey(Key('goalRow-$goalId')));
        await tester.pumpAndSettle();

        await _contributeLinked(tester, txId, amountText: '25000');
        expect(
          (await db.goalsDao.getContributions(goalId))
              .single
              .linkedTransactionId,
          txId,
        );

        // A note-only edit is not money-relevant: the link survives.
        await _openTransactionDetail(tester, txId);
        await _openTransactionEditor(tester);
        await tester.enterText(
          find.byKey(const Key('quickAddNoteField')),
          'groceries',
        );
        await tester.pump();
        await tester.pump();
        await _saveAndDismissDetail(tester);
        await _backToGoalDetail(tester);

        final contribution = (await db.goalsDao.getContributions(goalId))
            .single;
        expect(contribution.linkedTransactionId, txId);
        expect(find.text('Linked'), findsWidgets);
      } finally {
        await _closeDatabase(tester, db);
      }
    });
  });

  group('debt link detach (acceptance)', () {
    testWidgets(
      'a money-relevant transaction edit detaches a debt payment link',
      (tester) async {
        final (db, txId) = await _pumpSeededApp(tester);
        try {
          final service = DebtsService(db);
          final debtId = await service.createDebt(
            DebtDraft(
              direction: DebtDirection.borrowed,
              counterparty: 'Marco',
              amountMinor: 100000,
              currencyCode: 'USD',
              date: DateTime(2026, 9, 15),
            ),
          );
          await service.addPayment(
            PaymentDraft(
              debtId: debtId,
              amountMinor: 25000,
              date: DateTime(2026, 10),
              linkedTransactionId: txId,
            ),
          );
          await tester.pumpAndSettle();

          expect(
            (await db.debtsDao.getPayments(debtId)).single.linkedTransactionId,
            txId,
          );

          // Money-relevant edit through the UI: expense → income.
          // (Scroll first: the switcher overlaps the bottom nav's Add
          // button; see the goal test above.)
          await _openTransactionDetail(tester, txId);
          await _openTransactionEditor(tester);
          await tester.drag(
            find.byType(SingleChildScrollView).first,
            const Offset(0, -300),
            warnIfMissed: false,
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.descendant(
              of: find.byType(SegmentedButton<TransactionType>),
              matching: find.text('Income'),
            ),
          );
          await tester.pumpAndSettle();
          await _saveAndDismissDetail(tester);

          // The debt payment link detaches; the payment survives and the
          // remaining balance is unchanged.
          final payment = (await db.debtsDao.getPayments(debtId)).single;
          expect(payment.linkedTransactionId, isNull);
          expect(payment.amountMinor, 25000);
          final debt = (await db.debtsDao.getDebt(debtId))!;
          expect(debt.amountMinor - 25000, 75000);
        } finally {
          await _closeDatabase(tester, db);
        }
      },
    );
  });
}
