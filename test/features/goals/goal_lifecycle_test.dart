import 'package:budgetwise/app.dart';
import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/goals/data/goal_milestone_alerts.dart';
import 'package:budgetwise/features/goals/domain/goal_progress.dart';
import 'package:budgetwise/features/notifications/data/notification_channels.dart';
import 'package:budgetwise/features/notifications/data/notification_providers.dart';
import 'package:budgetwise/features/setup/data/setup_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';
import '../notifications/fake_notifications_service.dart';

/// Pumps the full app on a seeded in-memory database and returns it.
///
/// Seeds setup-complete, one USD cash account, one expense category, and
/// one USD expense transaction: the dashboard only renders its body (with
/// the goals card) once at least one transaction exists. Pass [fake] to
/// capture notifications through the mocked notifications service.
///
/// The caller owns the returned database: release it with
/// [_closeDatabase] after the test body.
Future<AppDatabase> _pumpSeededApp(
  WidgetTester tester, {
  FakeNotificationsService? fake,
}) async {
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
  await db.transactionsDao.createTransaction(
    type: TransactionType.expense,
    amountMinor: 5000,
    currencyCode: 'USD',
    accountId: accountId,
    occurredAt: dateOnly(DateTime.now()),
    categoryId: categoryId,
    payee: 'Store',
  );
  final overrides = [
    appDatabaseProvider.overrideWithValue(db),
    if (fake != null) notificationsServiceProvider.overrideWithValue(fake),
  ];
  await tester.pumpWidget(
    ProviderScope(overrides: overrides, child: const BudgetWiseApp()),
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

/// Opens the goals list and returns the single seeded goal's id.
Future<String> _openGoalDetail(WidgetTester tester, AppDatabase db) async {
  await tester.tap(find.byKey(const Key('dashGoalsViewAll')));
  await tester.pumpAndSettle();
  return (await db.select(db.goals).get()).single.id;
}

/// Saves a contribution/withdrawal of [amountText] major units through the
/// contribution sheet opened from [sheetButtonKey].
Future<void> _saveEntry(
  WidgetTester tester,
  Key sheetButtonKey,
  String amountText,
) async {
  await tester.tap(find.byKey(sheetButtonKey));
  await tester.pumpAndSettle();

  await tester.enterText(
    find.byKey(const Key('contributionAmountField')),
    amountText,
  );
  await tester.pump();
  await tester.pump();

  final saveButton = find.byKey(const Key('contributionSaveButton'));
  await tester.ensureVisible(saveButton);
  await tester.pumpAndSettle();
  await tester.tap(saveButton);
  await tester.pumpAndSettle();
}

/// Polls until [condition] holds (advancing the fake clock so async
/// notifier/scheduler work settles), then asserts it.
Future<void> _pumpUntilTrue(
  WidgetTester tester,
  bool Function() condition, {
  int attempts = 40,
}) async {
  for (var i = 0; i < attempts && !condition(); i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(condition(), isTrue);
}

void main() {
  group('goal lifecycle', () {
    testWidgets('create → contribute → withdraw updates progress live', (
      tester,
    ) async {
      final db = await _pumpSeededApp(tester);
      try {
        await _createGoalViaEditor(
          tester,
          name: 'Emergency fund',
          amountText: '100000',
        );
        final goalId = await _openGoalDetail(tester, db);
        await tester.tap(find.byKey(Key('goalRow-$goalId')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('goalDetailTitle')), findsOneWidget);

        // Contribute $25,000: the ring header shows the new saved total.
        await _saveEntry(tester, const Key('contributeButton'), '25000');
        expect(find.textContaining('25,000'), findsWidgets);

        // Withdraw $5,000: the same total re-derives live.
        await _saveEntry(tester, const Key('withdrawButton'), '5000');
        expect(find.textContaining('20,000'), findsWidgets);

        // The contribution history holds both entries.
        final entries = await db.goalsDao.getContributions(goalId);
        // Amounts are minor units; order is by recency but the timestamps
        // can tie, so compare as a set.
        expect(entries.map((e) => e.amountMinor).toSet(), {2500000, -500000});
        expect(entries.fold<int>(0, (sum, e) => sum + e.amountMinor), 2000000);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets(
      'reaching 100% fires a milestone notification through the fake service',
      (tester) async {
        final fake = FakeNotificationsService();
        final db = await _pumpSeededApp(tester, fake: fake);
        try {
          await _createGoalViaEditor(
            tester,
            name: 'Emergency fund',
            amountText: '100000',
          );
          final goalId = await _openGoalDetail(tester, db);
          await tester.tap(find.byKey(Key('goalRow-$goalId')));
          await tester.pumpAndSettle();

          // One contribution to 100% crosses all four milestones at once.
          await _saveEntry(tester, const Key('contributeButton'), '100000');

          // Arm the milestone tracker chain explicitly: in a widget test
          // the StreamProvider upstream can stay paused without an
          // external listener (see the triggers' implementation note).
          ProviderScope.containerOf(tester.element(find.byType(Scaffold).first))
              .listen<List<GoalMilestoneEvent>>(
                goalMilestoneAlertsProvider,
                (_, _) {},
              );

          await tester.pump(const Duration(milliseconds: 500));

          // The app startup armed the notification triggers; the milestone
          // tracker evaluates through the contributions stream and the
          // scheduler fires through the mocked service.
          await _pumpUntilTrue(
            tester,
            () => fake.scheduled.any(
              (s) =>
                  s.channel == NotificationChannelId.goalMilestones &&
                  s.body == "Goal 'Emergency fund' reached 100%",
            ),
          );

          final milestoneSchedules = fake.scheduled
              .where((s) => s.channel == NotificationChannelId.goalMilestones)
              .toList();
          expect(milestoneSchedules, hasLength(4));
          expect(milestoneSchedules.map((s) => s.body), [
            "Goal 'Emergency fund' reached 25%",
            "Goal 'Emergency fund' reached 50%",
            "Goal 'Emergency fund' reached 75%",
            "Goal 'Emergency fund' reached 100%",
          ]);
          expect(milestoneSchedules.map((s) => s.body), [
            "Goal 'Emergency fund' reached 25%",
            "Goal 'Emergency fund' reached 50%",
            "Goal 'Emergency fund' reached 75%",
            "Goal 'Emergency fund' reached 100%",
          ]);
        } finally {
          await _closeDatabase(tester, db);
        }
      },
    );
  });
}
