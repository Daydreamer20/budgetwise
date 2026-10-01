import 'package:budgetwise/app.dart';
import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/debts.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/dashboard/dashboard_screen.dart';
import 'package:budgetwise/features/debts/data/debts_service.dart';
import 'package:budgetwise/features/setup/data/setup_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../core/database/test_database.dart';

/// Pumps the full app on a seeded in-memory database and returns it.
///
/// Seeds setup-complete, one PHP cash account, one expense category, and
/// one expense transaction: the dashboard only renders its body (with the
/// debts card) once at least one transaction exists.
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

/// Fills the debt editor's required fields and saves.
Future<void> _fillDebtEditor(
  WidgetTester tester, {
  required String counterparty,
  required String amountText,
}) async {
  await tester.enterText(
    find.byKey(const Key('debtCounterpartyField')),
    counterparty,
  );
  await tester.enterText(find.byKey(const Key('debtAmountField')), amountText);
  // The sheet listens to field changes; settle them before saving.
  await tester.pump();
  await tester.pump();

  final saveButton = find.byKey(const Key('debtSaveButton'));
  await tester.ensureVisible(saveButton);
  await tester.pumpAndSettle();
  await tester.tap(saveButton);
  await tester.pumpAndSettle();
}

Future<String> _onlyDebtId(AppDatabase db) async =>
    (await db.debtsDao.getDebts()).single.id;

/// Opens the popup menu on the debt detail screen.
Future<void> _openDetailMenu(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('debtDetailMenu')));
  await tester.pumpAndSettle();
}

/// Pumps until [finder] matches or [attempts] run out. StreamProviders
/// deliver their first event a beat after the first subscription, which
/// `pumpAndSettle` alone does not always cover.
Future<void> _pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  int attempts = 20,
}) async {
  for (var i = 0; i < attempts && finder.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  group('debts widget flows', () {
    testWidgets('the empty dashboard card opens the debt editor', (
      tester,
    ) async {
      final db = await _pumpSeededApp(tester);
      try {
        await tester.tap(find.byKey(const Key('dashDebtsCreateCta')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('debtEditorTitle')), findsOneWidget);
        expect(find.byKey(const Key('debtCounterpartyField')), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('creating a debt shows it on the debts screen', (tester) async {
      final db = await _pumpSeededApp(tester);
      try {
        await tester.tap(find.byKey(const Key('dashDebtsCreateCta')));
        await tester.pumpAndSettle();
        await _fillDebtEditor(
          tester,
          counterparty: 'Marco',
          amountText: '1000',
        );

        // The empty card is replaced by the populated card.
        expect(find.byKey(const Key('dashDebtsEmpty')), findsNothing);
        expect(find.byKey(const Key('dashDebtsCard')), findsOneWidget);

        await tester.tap(find.byKey(const Key('dashDebtsViewAll')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('debtsTitle')), findsOneWidget);

        final debtId = await _onlyDebtId(db);
        expect(find.byKey(Key('debtRow-$debtId')), findsOneWidget);
        expect(find.text('Marco'), findsWidgets);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('recording a payment updates the remaining balance', (
      tester,
    ) async {
      final db = await _pumpSeededApp(tester);
      try {
        final service = DebtsService(db);
        final debtId = await service.createDebt(
          DebtDraft(
            direction: DebtDirection.lent,
            counterparty: 'Marco',
            amountMinor: 100000,
            currencyCode: 'PHP',
            date: DateTime(2026, 9, 15),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('dashDebtsViewAll')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(Key('debtRow-$debtId')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('debtDetailTitle')), findsOneWidget);

        await tester.tap(find.byKey(const Key('recordPaymentButton')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('paymentAmountField')),
          '250',
        );
        await tester.pump();
        await tester.pump();
        final saveButton = find.byKey(const Key('paymentSaveButton'));
        await tester.ensureVisible(saveButton);
        await tester.pumpAndSettle();
        await tester.tap(saveButton);
        await tester.pumpAndSettle();

        // Remaining dropped from ₱1,000.00 to ₱750.00; the history row
        // shows the payment.
        final paymentId = (await db.debtsDao.getPayments(debtId)).single.id;
        expect(find.byKey(Key('paymentRow-$paymentId')), findsOneWidget);
        expect(find.textContaining('750'), findsWidgets);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('closing with a remainder warns and moves the debt', (
      tester,
    ) async {
      final db = await _pumpSeededApp(tester);
      try {
        final service = DebtsService(db);
        final debtId = await service.createDebt(
          DebtDraft(
            direction: DebtDirection.borrowed,
            counterparty: 'Ana',
            amountMinor: 100000,
            currencyCode: 'PHP',
            date: DateTime(2026, 9, 15),
          ),
        );
        await service.addPayment(
          PaymentDraft(
            debtId: debtId,
            amountMinor: 40000,
            date: DateTime(2026, 9, 20),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('dashDebtsViewAll')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(Key('debtRow-$debtId')));
        await tester.pumpAndSettle();

        await _openDetailMenu(tester);
        await tester.tap(find.byKey(const Key('debtMenuClose')));
        await tester.pumpAndSettle();

        // The confirm dialog calls out the forgiven remainder.
        expect(find.textContaining('forgiven'), findsOneWidget);
        await tester.tap(find.byKey(const Key('confirmCloseDebtButton')));
        await tester.pumpAndSettle();

        // The detail screen now shows the Closed status.
        expect(find.text('Closed'), findsWidgets);

        // Back on the list: gone from Open, present under Closed.
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(find.byKey(Key('debtRow-$debtId')), findsNothing);
        await tester.tap(find.text('Closed'));
        await tester.pumpAndSettle();
        await _pumpUntilFound(tester, find.byKey(Key('debtRow-$debtId')));
        expect(find.byKey(Key('debtRow-$debtId')), findsOneWidget);

        // Reopening brings it back to the open list.
        await tester.tap(find.byKey(Key('debtRow-$debtId')));
        await tester.pumpAndSettle();
        await _openDetailMenu(tester);
        await tester.tap(find.byKey(const Key('debtMenuReopen')));
        await tester.pumpAndSettle();
        expect(find.text('Closed'), findsNothing);
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        await _pumpUntilFound(tester, find.byKey(Key('debtRow-$debtId')));
        expect(find.byKey(Key('debtRow-$debtId')), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('an overdue debt renders in the overdue section', (
      tester,
    ) async {
      final db = await _pumpSeededApp(tester);
      try {
        final service = DebtsService(db);
        final overdueId = await service.createDebt(
          DebtDraft(
            direction: DebtDirection.lent,
            counterparty: 'Marco',
            amountMinor: 100000,
            currencyCode: 'PHP',
            date: DateTime(2026, 8),
            dueDate: dateOnly(DateTime.now()).subtract(const Duration(days: 3)),
          ),
        );
        await service.createDebt(
          DebtDraft(
            direction: DebtDirection.lent,
            counterparty: 'Ana',
            amountMinor: 50000,
            currencyCode: 'PHP',
            date: DateTime(2026, 9),
            dueDate: dateOnly(DateTime.now()).add(const Duration(days: 10)),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('dashDebtsViewAll')));
        await tester.pumpAndSettle();

        expect(find.text('Overdue'), findsWidgets);
        expect(find.text('3 days overdue'), findsWidgets);
        expect(find.byKey(Key('debtRow-$overdueId')), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('the dashboard card aggregates lent and borrowed', (
      tester,
    ) async {
      final db = await _pumpSeededApp(tester);
      try {
        final service = DebtsService(db);
        final lentId = await service.createDebt(
          DebtDraft(
            direction: DebtDirection.lent,
            counterparty: 'Marco',
            amountMinor: 100000,
            currencyCode: 'PHP',
            date: DateTime(2026, 9, 15),
          ),
        );
        await service.addPayment(
          PaymentDraft(
            debtId: lentId,
            amountMinor: 25000,
            date: DateTime(2026, 9, 20),
          ),
        );
        await service.createDebt(
          DebtDraft(
            direction: DebtDirection.borrowed,
            counterparty: 'Ana',
            amountMinor: 50000,
            currencyCode: 'PHP',
            date: DateTime(2026, 9, 15),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('dashDebtsCard')), findsOneWidget);
        expect(find.byKey(const Key('dashDebt-lent-PHP')), findsOneWidget);
        expect(find.byKey(const Key('dashDebt-borrowed-PHP')), findsOneWidget);
        // ₱750.00 lent outstanding, ₱500.00 borrowed outstanding.
        expect(find.textContaining('750'), findsWidgets);
        expect(find.textContaining('500'), findsWidgets);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('a payment can link to a real transaction', (tester) async {
      final db = await _pumpSeededApp(tester);
      try {
        final service = DebtsService(db);
        final debtId = await service.createDebt(
          DebtDraft(
            direction: DebtDirection.lent,
            counterparty: 'Marco',
            amountMinor: 100000,
            currencyCode: 'PHP',
            date: DateTime(2026, 9, 15),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('dashDebtsViewAll')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(Key('debtRow-$debtId')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('recordPaymentButton')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('debtLinkTransactionButton')));
        await tester.pumpAndSettle();
        // The seeded PHP expense transaction is offered.
        await _pumpUntilFound(tester, find.text('Store'));
        expect(find.text('Store'), findsOneWidget);
        await tester.tap(find.text('Store'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('paymentAmountField')),
          '100',
        );
        await tester.pump();
        await tester.pump();
        final saveButton = find.byKey(const Key('paymentSaveButton'));
        await tester.ensureVisible(saveButton);
        await tester.pumpAndSettle();
        await tester.tap(saveButton);
        await tester.pumpAndSettle();

        // The history row carries the linked badge.
        expect(find.text('Linked'), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('the /debts route resolves with the dashboard tab', (
      tester,
    ) async {
      final db = openTestDatabase();
      try {
        await SetupSettings(db.settingsDao).setSetupComplete();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: const BudgetWiseApp(),
          ),
        );
        await tester.pumpAndSettle();
        GoRouter.of(tester.element(find.byType(DashboardScreen))).go('/debts');
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('debtsTitle')), findsOneWidget);
        // The dashboard tab stays selected under the nested route.
        expect(find.byType(NavigationBar), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });
  });
}
