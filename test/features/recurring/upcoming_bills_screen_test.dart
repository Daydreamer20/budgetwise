import 'package:budgetwise/app.dart';
import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/recurring_rules.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/dashboard/dashboard_screen.dart';
import 'package:budgetwise/features/recurring/data/bills_providers.dart';
import 'package:budgetwise/features/recurring/data/recurring_engine.dart';
import 'package:budgetwise/features/recurring/data/recurring_service.dart';
import 'package:budgetwise/features/recurring/domain/upcoming_bills.dart';
import 'package:budgetwise/features/recurring/presentation/upcoming_bills_screen.dart';
import 'package:budgetwise/features/setup/data/setup_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../core/database/test_database.dart';

/// Seeds one account and returns its id.
Future<String> seedAccount(AppDatabase db) {
  return db.accountsDao.createAccount(
    name: 'Checking',
    type: AccountType.bank,
    currencyCode: 'PHP',
    openingBalanceMinor: 100000,
    openingDate: dateOnly(DateTime.now()),
  );
}

/// Creates an ask-first weekly rule and returns its id.
Future<String> seedWeeklyRule(
  AppDatabase db, {
  required String accountId,
  required DateTime startDate,
  String name = 'Gym',
}) {
  return RecurringService(db).createRule(
    RecurringRuleDraft(
      name: name,
      type: TransactionType.expense,
      amountMinor: 150000,
      currencyCode: 'PHP',
      accountId: accountId,
      frequency: RecurrenceFrequency.weekly,
      startDate: startDate,
      mode: RecurringMode.askFirst,
    ),
  );
}

/// Pumps the full app on [db] with setup complete, then navigates to
/// `/bills` like a bill-reminder notification tap would.
Future<void> pumpBillsScreen(WidgetTester tester, AppDatabase db) async {
  // Tall surface: the paid section sits below the 600px fold of the
  // default test window, and ListView builds lazily.
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1.0;
  await SetupSettings(db.settingsDao).setSetupComplete();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: const BudgetWiseApp(),
    ),
  );
  await tester.pumpAndSettle();
  GoRouter.of(tester.element(find.byType(DashboardScreen))).go('/bills');
  await tester.pumpAndSettle();
}

Future<void> unmount(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(Container());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

String dateKey(DateTime day) => '${day.year}-${day.month}-${day.day}';

void main() {
  group('UpcomingBillsScreen', () {
    testWidgets('shows overdue, upcoming, and paid sections', (tester) async {
      final db = openTestDatabase();
      try {
        final accountId = await seedAccount(db);
        final today = dateOnly(DateTime.now());
        // Weekly ask-first rule: occurrences today-21/-14/-7 (overdue),
        // today/+7/+14/+21/+28 (upcoming).
        final ruleId = await seedWeeklyRule(
          db,
          accountId: accountId,
          startDate: addDays(today, -21),
        );
        // Confirm today's occurrence so a paid section exists.
        final rule = await db.recurringRulesDao.getRule(ruleId);
        await RecurringEngine(db).postOccurrence(rule: rule!, dueDate: today);
        await pumpBillsScreen(tester, db);

        expect(find.byType(UpcomingBillsScreen), findsOneWidget);
        expect(find.text('Upcoming bills'), findsOneWidget);
        expect(find.text('Overdue'), findsOneWidget);
        expect(find.text('Upcoming'), findsOneWidget);
        expect(find.text('Paid'), findsOneWidget);

        // Three overdue rows, each with a mark-paid button; the confirmed
        // occurrence is in the paid section.
        for (final day in [
          addDays(today, -21),
          addDays(today, -14),
          addDays(today, -7),
        ]) {
          expect(
            find.byKey(Key('billRow-$ruleId-${dateKey(day)}')),
            findsOneWidget,
          );
          expect(
            find.byKey(Key('markPaid-$ruleId-${dateKey(day)}')),
            findsOneWidget,
          );
        }
        expect(
          find.byKey(Key('billPaid-$ruleId-${dateKey(today)}')),
          findsOneWidget,
        );
        // Five upcoming rows (today through today+28).
        for (final day in [
          today,
          addDays(today, 7),
          addDays(today, 14),
          addDays(today, 21),
          addDays(today, 28),
        ]) {
          expect(
            find.byKey(Key('billRow-$ruleId-${dateKey(day)}')),
            findsOneWidget,
          );
        }
        // Per-currency upcoming total: 4 x PHP 1,500.00 (today's is paid).
        expect(find.textContaining('6,000.00'), findsOneWidget);
      } finally {
        tester.view.resetPhysicalSize();
        await unmount(tester, db);
      }
    });

    testWidgets('mark paid on an upcoming bill flips the row to paid', (
      tester,
    ) async {
      final db = openTestDatabase();
      try {
        final accountId = await seedAccount(db);
        final today = dateOnly(DateTime.now());
        final ruleId = await seedWeeklyRule(
          db,
          accountId: accountId,
          startDate: addDays(today, -21),
        );
        await pumpBillsScreen(tester, db);

        final buttonKey = Key('markPaid-$ruleId-${dateKey(today)}');
        expect(find.byKey(buttonKey), findsOneWidget);
        await tester.tap(find.byKey(buttonKey));
        await tester.pumpAndSettle();

        // A transaction is linked to the rule on the due date …
        final posted = await db.transactionsDao.getPostedDueDates(ruleId);
        expect(posted.map(dateOnly), contains(today));
        // … the row moved to the paid section, and the button is gone.
        expect(find.text('Paid'), findsOneWidget);
        expect(
          find.byKey(Key('billPaid-$ruleId-${dateKey(today)}')),
          findsOneWidget,
        );
        expect(find.byKey(buttonKey), findsNothing);
        expect(find.text('Marked as paid'), findsOneWidget);
      } finally {
        tester.view.resetPhysicalSize();
        await unmount(tester, db);
      }
    });

    testWidgets('mark paid on an overdue bill resolves it off the screen', (
      tester,
    ) async {
      final db = openTestDatabase();
      try {
        final accountId = await seedAccount(db);
        final today = dateOnly(DateTime.now());
        final dueDay = addDays(today, -7);
        final ruleId = await seedWeeklyRule(
          db,
          accountId: accountId,
          startDate: addDays(today, -21),
        );
        await pumpBillsScreen(tester, db);

        final buttonKey = Key('markPaid-$ruleId-${dateKey(dueDay)}');
        await tester.tap(find.byKey(buttonKey));
        await tester.pumpAndSettle();

        // The transaction is posted …
        final posted = await db.transactionsDao.getPostedDueDates(ruleId);
        expect(posted.map(dateOnly), contains(dueDay));
        // … and the resolved overdue bill leaves the screen: paid history
        // lives in the transaction list, not here.
        expect(
          find.byKey(Key('billRow-$ruleId-${dateKey(dueDay)}')),
          findsNothing,
        );
        expect(find.byKey(buttonKey), findsNothing);
        expect(find.text('Paid'), findsNothing);
        expect(find.text('Marked as paid'), findsOneWidget);
      } finally {
        tester.view.resetPhysicalSize();
        await unmount(tester, db);
      }
    });

    testWidgets('mark paid twice leaves exactly one transaction', (
      tester,
    ) async {
      final db = openTestDatabase();
      try {
        final accountId = await seedAccount(db);
        final today = dateOnly(DateTime.now());
        final dueDay = addDays(today, -7);
        final ruleId = await seedWeeklyRule(
          db,
          accountId: accountId,
          startDate: addDays(today, -21),
        );
        await pumpBillsScreen(tester, db);

        // Post directly through the notifier twice (the second tap can't
        // happen in the UI — the button disappears after the first).
        final container = ProviderScope.containerOf(
          tester.element(find.byType(UpcomingBillsScreen)),
        );
        final rule = await db.recurringRulesDao.getRule(ruleId);
        final bill = BillOccurrence(
          rule: rule!,
          dueDate: dueDay,
          status: BillStatus.overdue,
          canMarkPaid: true,
        );
        final notifier = container.read(upcomingBillsProvider.notifier);
        expect(await notifier.markPaid(bill), isTrue);
        expect(await notifier.markPaid(bill), isFalse);

        final posted = await db.transactionsDao.getPostedDueDates(ruleId);
        expect(posted.where((d) => dateOnly(d) == dueDay), hasLength(1));
      } finally {
        tester.view.resetPhysicalSize();
        await unmount(tester, db);
      }
    });

    testWidgets('shows the no-rules empty state', (tester) async {
      final db = openTestDatabase();
      try {
        await pumpBillsScreen(tester, db);

        expect(find.text('No recurring bills'), findsOneWidget);
        expect(find.byType(UpcomingBillsScreen), findsOneWidget);
      } finally {
        tester.view.resetPhysicalSize();
        await unmount(tester, db);
      }
    });

    testWidgets('shows the all-caught-up empty state', (tester) async {
      final db = openTestDatabase();
      try {
        final accountId = await seedAccount(db);
        // A rule whose schedule is exhausted: nothing due anywhere.
        await RecurringService(db).createRule(
          RecurringRuleDraft(
            name: 'Old subscription',
            type: TransactionType.expense,
            amountMinor: 99900,
            currencyCode: 'PHP',
            accountId: accountId,
            frequency: RecurrenceFrequency.monthly,
            startDate: DateTime(2025, 1, 5),
            endDate: DateTime(2025, 6, 5),
            mode: RecurringMode.autoPost,
          ),
        );
        await pumpBillsScreen(tester, db);

        expect(find.text('All caught up'), findsOneWidget);
        expect(find.text('No bills due in the next 30 days.'), findsOneWidget);
      } finally {
        tester.view.resetPhysicalSize();
        await unmount(tester, db);
      }
    });
  });
}
