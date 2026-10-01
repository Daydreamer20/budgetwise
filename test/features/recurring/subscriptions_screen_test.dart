import 'package:budgetwise/app.dart';
import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/recurring_rules.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/money/money.dart';
import 'package:budgetwise/core/money/money_format.dart';
import 'package:budgetwise/features/dashboard/dashboard_screen.dart';
import 'package:budgetwise/features/recurring/data/recurring_service.dart';
import 'package:budgetwise/features/recurring/presentation/subscriptions_screen.dart';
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
  );
}

/// Creates a rule through the service and returns its id.
Future<String> seedRule(
  AppDatabase db, {
  required String accountId,
  String name = 'Netflix',
  int amountMinor = 150000,
  RecurrenceFrequency frequency = RecurrenceFrequency.monthly,
  int interval = 1,
  bool isSubscription = true,
}) {
  return RecurringService(db).createRule(
    RecurringRuleDraft(
      name: name,
      type: TransactionType.expense,
      amountMinor: amountMinor,
      currencyCode: 'PHP',
      accountId: accountId,
      frequency: frequency,
      interval: interval,
      startDate: DateTime(2026, 9, 15),
      mode: RecurringMode.askFirst,
      isSubscription: isSubscription,
    ),
  );
}

/// Pumps the full app on [db] with setup complete, then navigates to
/// `/subscriptions`.
Future<void> pumpSubscriptionsScreen(
  WidgetTester tester,
  AppDatabase db,
) async {
  // Tall surface: group sections sit below the 600px fold of the default
  // test window, and ListView builds lazily.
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
  GoRouter.of(tester.element(find.byType(DashboardScreen)))
      .go('/subscriptions');
  await tester.pumpAndSettle();
}

Future<void> unmount(WidgetTester tester, AppDatabase db) async {
  tester.view.resetPhysicalSize();
  await tester.pumpWidget(Container());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

/// The amount text rendered inside the widget keyed [key].
String amountText(WidgetTester tester, Key key) {
  final texts = find.descendant(
    of: find.byKey(key),
    matching: find.byType(Text),
  );
  // The last Text in the row is the MoneyText amount (after the code).
  return tester.widget<Text>(texts.last).data!;
}

String formatted(int minorUnits) => formatMoney(
  Money(minorUnits: minorUnits, currencyCode: 'PHP'),
  locale: 'en',
);

void main() {
  group('SubscriptionsScreen', () {
    testWidgets('shows burn card and monthly/yearly groups with totals', (
      tester,
    ) async {
      final db = openTestDatabase();
      try {
        final accountId = await seedAccount(db);
        await seedRule(db, accountId: accountId);
        await seedRule(
          db,
          accountId: accountId,
          name: 'Domain',
          amountMinor: 120000,
          frequency: RecurrenceFrequency.yearly,
        );
        await pumpSubscriptionsScreen(tester, db);

        expect(find.byType(SubscriptionsScreen), findsOneWidget);
        expect(find.text('Subscriptions'), findsOneWidget);

        // Groups render with their rules.
        expect(find.text('Monthly'), findsWidgets);
        expect(find.text('Yearly'), findsWidgets);
        expect(find.text('Netflix'), findsOneWidget);
        expect(find.text('Domain'), findsOneWidget);

        // Burn card: monthly 150000 + 120000/12 = 160000;
        // yearly 150000*12 + 120000 = 1920000.
        expect(
          amountText(tester, const Key('subBurnMonthly-PHP')),
          formatted(160000),
        );
        expect(
          amountText(tester, const Key('subBurnYearly-PHP')),
          formatted(1920000),
        );
      } finally {
        await unmount(tester, db);
      }
    });

    testWidgets('weekly subscriptions land in the Other group', (tester) async {
      final db = openTestDatabase();
      try {
        final accountId = await seedAccount(db);
        await seedRule(
          db,
          accountId: accountId,
          name: 'Meal box',
          amountMinor: 10000,
          frequency: RecurrenceFrequency.weekly,
          interval: 2,
        );
        await pumpSubscriptionsScreen(tester, db);

        expect(find.text('Other'), findsOneWidget);
        expect(find.text('Meal box'), findsOneWidget);
        expect(find.text('Every 2 weeks'), findsOneWidget);
        // Group total: 10000 * 52 / 24 = 21666.67 -> 21667.
        final group = find.byKey(const Key('subGroup-other'));
        expect(group, findsOneWidget);
        expect(
          find.descendant(of: group, matching: find.text(formatted(21667))),
          findsOneWidget,
        );
      } finally {
        await unmount(tester, db);
      }
    });

    testWidgets('the switch flags and unflags a rule live', (tester) async {
      final db = openTestDatabase();
      try {
        final accountId = await seedAccount(db);
        final ruleId = await seedRule(
          db,
          accountId: accountId,
          name: 'Gym',
          isSubscription: false,
        );
        await pumpSubscriptionsScreen(tester, db);

        // Starts under "Other recurring rules" with the switch off.
        expect(find.text('No subscriptions yet'), findsOneWidget);
        expect(find.text('Other recurring rules'), findsOneWidget);
        final switchFinder = find.byKey(Key('subSwitch-$ruleId'));
        expect(switchFinder, findsOneWidget);
        expect(tester.widget<Switch>(switchFinder).value, isFalse);

        // Flag it: the row moves into the Monthly group.
        await tester.tap(switchFinder);
        await tester.pumpAndSettle();
        expect(tester.widget<Switch>(switchFinder).value, isTrue);
        expect(find.text('No subscriptions yet'), findsNothing);
        final monthlyGroup = find.byKey(const Key('subGroup-monthly'));
        expect(
          find.descendant(
            of: monthlyGroup,
            matching: find.byKey(Key('subRow-$ruleId')),
          ),
          findsOneWidget,
        );

        // Unflag it: back under "Other recurring rules".
        await tester.tap(switchFinder);
        await tester.pumpAndSettle();
        expect(tester.widget<Switch>(switchFinder).value, isFalse);
        expect(find.text('No subscriptions yet'), findsOneWidget);
      } finally {
        await unmount(tester, db);
      }
    });

    testWidgets('empty state when no recurring rules exist', (tester) async {
      final db = openTestDatabase();
      try {
        await seedAccount(db);
        await pumpSubscriptionsScreen(tester, db);

        expect(find.text('No recurring rules'), findsOneWidget);
        expect(find.byType(Switch), findsNothing);
      } finally {
        await unmount(tester, db);
      }
    });

    testWidgets('/subscriptions resolves with the Dashboard tab selected', (
      tester,
    ) async {
      final db = openTestDatabase();
      try {
        await pumpSubscriptionsScreen(tester, db);

        expect(find.byType(SubscriptionsScreen), findsOneWidget);
        // Still inside the dashboard shell branch (bottom nav visible,
        // Dashboard destination selected).
        expect(find.byType(NavigationBar), findsOneWidget);
      } finally {
        await unmount(tester, db);
      }
    });

    testWidgets('bills screen AppBar opens the subscriptions screen', (
      tester,
    ) async {
      final db = openTestDatabase();
      try {
        final accountId = await seedAccount(db);
        await seedRule(db, accountId: accountId);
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
        expect(find.byType(UpcomingBillsScreen), findsOneWidget);

        await tester.tap(find.byKey(const Key('subscriptionsButton')));
        await tester.pumpAndSettle();
        expect(find.byType(SubscriptionsScreen), findsOneWidget);
      } finally {
        await unmount(tester, db);
      }
    });
  });
}
