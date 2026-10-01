import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/goals/data/goal_milestone_alerts.dart';
import 'package:budgetwise/features/goals/domain/goal_progress.dart';
import 'package:budgetwise/features/notifications/data/notification_providers.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// Tests for [GoalMilestoneAlerts]: the once-per-(goal, milestone) firing
/// policy with Settings-table persistence.
void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() async {
    db = openTestDatabase();
    container =
        ProviderContainer(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
          )
          // Subscribe to arm the notifier (listeners drive evaluation).
          ..listen<List<GoalMilestoneEvent>>(
            goalMilestoneAlertsProvider,
            (_, _) {},
          );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<String> createGoal({
    String name = 'Emergency fund',
    int targetAmountMinor = 100000,
  }) => db.goalsDao.createGoal(
    name: name,
    targetAmountMinor: targetAmountMinor,
    currencyCode: 'PHP',
  );

  Future<void> contribute(String goalId, int amountMinor) =>
      db.goalsDao.addContribution(
        goalId: goalId,
        amountMinor: amountMinor,
        date: DateTime(2026, 10),
      );

  /// Lets drift stream events and the async tracker evaluation settle.
  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 300));

  /// Waits until at least [count] events are present (or times out).
  Future<void> waitForEvents(int count) async {
    for (var i = 0; i < 100; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      if (container.read(goalMilestoneAlertsProvider).length >= count) {
        return;
      }
    }
    fail('Timed out waiting for $count milestone events');
  }

  List<GoalMilestoneEvent> events() =>
      container.read(goalMilestoneAlertsProvider);

  group('GoalMilestoneAlerts', () {
    test('fires once when a contribution crosses 25%', () async {
      final goalId = await createGoal();
      await contribute(goalId, 25000);
      await waitForEvents(1);

      final event = events().single;
      expect(event.goalId, goalId);
      expect(event.goalName, 'Emergency fund');
      expect(event.milestoneBps, 2500);
    });

    test('a single large contribution fires every crossed milestone', () async {
      final goalId = await createGoal();
      await contribute(goalId, 100000);
      await waitForEvents(4);

      expect(events().map((e) => e.milestoneBps), [2500, 5000, 7500, 10000]);
    });

    test('milestones fire incrementally across contributions', () async {
      final goalId = await createGoal();
      await contribute(goalId, 25000);
      await waitForEvents(1);
      await contribute(goalId, 25000);
      await waitForEvents(2);

      expect(events().map((e) => e.milestoneBps), [2500, 5000]);
    });

    test('withdrawal then re-cross does not re-fire', () async {
      final goalId = await createGoal();
      await contribute(goalId, 50000);
      await waitForEvents(2);
      // Withdraw back under 25%, then save again past 50%.
      await contribute(goalId, -40000);
      await settle();
      await contribute(goalId, 40000);
      await settle();

      expect(events(), hasLength(2));
    });

    test('fired milestones persist in the Settings table', () async {
      final goalId = await createGoal();
      await contribute(goalId, 50000);
      await waitForEvents(2);

      final fired = await container
          .read(notificationSettingsProvider)
          .goalMilestonesFired();
      expect(fired[goalId], {2500, 5000});
    });

    test('restart does not re-fire persisted milestones', () async {
      final goalId = await createGoal();
      await contribute(goalId, 50000);
      await waitForEvents(2);

      // Simulate an app restart: a fresh container on the same database.
      container.dispose();
      container =
          ProviderContainer(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
          )..listen<List<GoalMilestoneEvent>>(
            goalMilestoneAlertsProvider,
            (_, _) {},
          );
      await settle();

      expect(events(), isEmpty);
      // A further contribution only fires what is still unfired.
      await contribute(goalId, 50000);
      await waitForEvents(2);
      expect(events().map((e) => e.milestoneBps), [7500, 10000]);
    });

    test('archived goals are skipped for evaluation', () async {
      final goalId = await createGoal();
      await db.goalsDao.setGoalArchived(goalId, archived: true);
      await contribute(goalId, 100000);
      await settle();

      // No evaluation while archived: nothing fires.
      expect(events(), isEmpty);
    });

    test(
      'unarchiving fires milestones never announced while archived',
      () async {
        final goalId = await createGoal();
        await db.goalsDao.setGoalArchived(goalId, archived: true);
        await contribute(goalId, 100000);
        await settle();
        expect(events(), isEmpty);

        await db.goalsDao.setGoalArchived(goalId, archived: false);
        await waitForEvents(4);

        expect(events().map((e) => e.milestoneBps), [2500, 5000, 7500, 10000]);
      },
    );

    test(
      'milestones fired before archiving never re-fire on unarchive',
      () async {
        final goalId = await createGoal();
        await contribute(goalId, 50000);
        await waitForEvents(2);
        await db.goalsDao.setGoalArchived(goalId, archived: true);
        await settle();
        await db.goalsDao.setGoalArchived(goalId, archived: false);
        await settle();

        expect(events(), hasLength(2));
      },
    );

    test('deleted goals are pruned from the persisted set', () async {
      final goalId = await createGoal();
      await contribute(goalId, 50000);
      await waitForEvents(2);
      await db.goalsDao.deleteGoal(goalId);
      await settle();

      final fired = await container
          .read(notificationSettingsProvider)
          .goalMilestonesFired();
      expect(fired, isEmpty);
    });

    test('a renamed goal keeps its fired set', () async {
      final goalId = await createGoal(name: 'Old name');
      await contribute(goalId, 25000);
      await waitForEvents(1);

      // Rename via a second contribution crossing 50%.
      await db.goalsDao.updateGoal(
        goalId,
        const GoalsCompanion(name: Value('New name')),
      );
      await contribute(goalId, 25000);
      await waitForEvents(2);

      expect(events().map((e) => e.milestoneBps), [2500, 5000]);
      // The event carries the name at evaluation time.
      expect(events().first.goalName, 'Old name');
      expect(events().last.goalName, 'New name');
    });
  });
}
