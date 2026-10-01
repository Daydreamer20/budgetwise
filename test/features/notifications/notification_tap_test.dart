import 'package:budgetwise/app.dart';
import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/budgets.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/recurring_rules.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/budgets/data/budget_service.dart';
import 'package:budgetwise/features/budgets/presentation/budget_detail_screen.dart';
import 'package:budgetwise/features/dashboard/dashboard_screen.dart';
import 'package:budgetwise/features/notifications/data/notification_payload.dart';
import 'package:budgetwise/features/notifications/data/notification_providers.dart';
import 'package:budgetwise/features/recurring/presentation/upcoming_bills_screen.dart';
import 'package:budgetwise/features/setup/data/setup_settings.dart';
import 'package:budgetwise/features/transactions/transactions_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';
import 'fake_notifications_service.dart';

/// Pumps the real app on [db] with the [fake] notification service.
///
/// The app's own startup path (`BudgetWiseApp._initNotifications`)
/// registers the tap handler on the fake — the test never wires the
/// callback itself, so [FakeNotificationsService.capturedTapHandler]
/// being non-null proves the production wiring ran.
Future<void> pumpApp(
  WidgetTester tester,
  AppDatabase db,
  FakeNotificationsService fake,
) async {
  await SetupSettings(db.settingsDao).setSetupComplete();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        notificationsServiceProvider.overrideWithValue(fake),
      ],
      child: const BudgetWiseApp(),
    ),
  );
  await tester.pumpAndSettle();
  expect(
    fake.capturedTapHandler,
    isNotNull,
    reason: 'the app must register its tap handler at startup',
  );
  expect(find.byType(DashboardScreen), findsOneWidget);
}

Future<void> unmount(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(Container());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

/// Seeds one account plus one ask-first rule; returns the rule id.
Future<String> seedRule(AppDatabase db) async {
  final accountId = await db.accountsDao.createAccount(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'PHP',
  );
  final categoryId = await db.categoriesDao.createCategory(
    name: 'Bills',
    kind: CategoryKind.expense,
  );
  return await db.recurringRulesDao.createRule(
    name: 'Rent',
    type: TransactionType.expense,
    amountMinor: 50000,
    currencyCode: 'PHP',
    accountId: accountId,
    categoryId: categoryId,
    frequency: RecurrenceFrequency.monthly,
    startDate: DateTime(2026, 9, 5),
    mode: RecurringMode.askFirst,
  );
}

/// Seeds one overall monthly budget; returns the budget id.
Future<String> seedBudget(AppDatabase db) {
  return BudgetService(db).createBudget(
    BudgetDraft(
      name: 'Groceries',
      scope: BudgetScope.overall,
      amountMinor: 50000,
      currencyCode: 'PHP',
      periodType: BudgetPeriodType.monthly,
      anchorStartDate: dateOnly(DateTime(2026, 10)),
    ),
  );
}

void main() {
  group('notification tap deep-links (mocked plugin)', () {
    testWidgets('bill reminder tap opens the upcoming-bills screen', (
      tester,
    ) async {
      final db = openTestDatabase();
      final fake = FakeNotificationsService();
      try {
        final ruleId = await seedRule(db);
        await pumpApp(tester, db, fake);

        fake.simulateTap(
          NotificationPayload(
            type: NotificationPayloadType.billReminder,
            id: ruleId,
          ).encode(),
        );
        await tester.pumpAndSettle();

        expect(find.byType(UpcomingBillsScreen), findsOneWidget);
      } finally {
        await unmount(tester, db);
      }
    });

    testWidgets('budget alert tap opens that budget\u2019s detail screen', (
      tester,
    ) async {
      final db = openTestDatabase();
      final fake = FakeNotificationsService();
      try {
        final budgetId = await seedBudget(db);
        await pumpApp(tester, db, fake);

        fake.simulateTap(
          NotificationPayload(
            type: NotificationPayloadType.budgetAlert,
            id: budgetId,
          ).encode(),
        );
        await tester.pumpAndSettle();

        expect(find.byType(BudgetDetailScreen), findsOneWidget);
      } finally {
        await unmount(tester, db);
      }
    });

    testWidgets('digest tap opens the dashboard', (tester) async {
      final db = openTestDatabase();
      final fake = FakeNotificationsService();
      try {
        await seedRule(db);
        await pumpApp(tester, db, fake);

        // Leave the dashboard first so the tap has somewhere to land.
        fake.simulateTap(
          const NotificationPayload(
            type: NotificationPayloadType.billReminder,
            id: 'rule-id',
          ).encode(),
        );
        await tester.pumpAndSettle();
        expect(find.byType(UpcomingBillsScreen), findsOneWidget);

        fake.simulateTap(
          const NotificationPayload(
            type: NotificationPayloadType.digest,
            id: '',
          ).encode(),
        );
        await tester.pumpAndSettle();

        expect(find.byType(DashboardScreen), findsOneWidget);
      } finally {
        await unmount(tester, db);
      }
    });

    testWidgets('recurring-posted batch tap opens the transactions list', (
      tester,
    ) async {
      final db = openTestDatabase();
      final fake = FakeNotificationsService();
      try {
        await seedRule(db);
        await pumpApp(tester, db, fake);

        fake.simulateTap(
          const NotificationPayload(
            type: NotificationPayloadType.recurringPosted,
            id: '2026-10-01',
          ).encode(),
        );
        await tester.pumpAndSettle();

        expect(find.byType(TransactionsScreen), findsOneWidget);
      } finally {
        await unmount(tester, db);
      }
    });

    testWidgets('ask-first summary tap opens the upcoming-bills screen', (
      tester,
    ) async {
      final db = openTestDatabase();
      final fake = FakeNotificationsService();
      try {
        final ruleId = await seedRule(db);
        await pumpApp(tester, db, fake);

        // The summary carries a rule id (not a batch date).
        fake.simulateTap(
          NotificationPayload(
            type: NotificationPayloadType.recurringPosted,
            id: ruleId,
          ).encode(),
        );
        await tester.pumpAndSettle();

        expect(find.byType(UpcomingBillsScreen), findsOneWidget);
      } finally {
        await unmount(tester, db);
      }
    });

    testWidgets('a garbage payload tap opens the dashboard', (tester) async {
      final db = openTestDatabase();
      final fake = FakeNotificationsService();
      try {
        await seedRule(db);
        await pumpApp(tester, db, fake);

        fake.simulateTap(
          const NotificationPayload(
            type: NotificationPayloadType.billReminder,
            id: 'rule-id',
          ).encode(),
        );
        await tester.pumpAndSettle();
        expect(find.byType(UpcomingBillsScreen), findsOneWidget);

        fake.simulateTap('not-json{{{');
        await tester.pumpAndSettle();

        expect(find.byType(DashboardScreen), findsOneWidget);
      } finally {
        await unmount(tester, db);
      }
    });
  });
}
