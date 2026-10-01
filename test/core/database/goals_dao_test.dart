import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';

import 'test_database.dart';

void main() {
  late AppDatabase db;
  late String accountId;

  setUp(() async {
    db = openTestDatabase();
    accountId = await db.accountsDao.createAccount(
      name: 'Cash',
      type: AccountType.cash,
      currencyCode: 'PHP',
    );
  });

  tearDown(() async {
    await db.close();
  });

  Future<String> createGoal({
    String name = 'Emergency fund',
    int targetAmountMinor = 100000,
    String currencyCode = 'PHP',
    DateTime? targetDate,
    String? linkedAccountId,
    String? icon,
    String? color,
  }) => db.goalsDao.createGoal(
    name: name,
    targetAmountMinor: targetAmountMinor,
    currencyCode: currencyCode,
    targetDate: targetDate,
    linkedAccountId: linkedAccountId,
    icon: icon,
    color: color,
  );

  Future<String> createTransaction() => db.transactionsDao.createTransaction(
    type: TransactionType.expense,
    amountMinor: 5000,
    currencyCode: 'PHP',
    accountId: accountId,
    occurredAt: DateTime(2026, 10, 5),
  );

  group('GoalsDao goals', () {
    test('createGoal round-trips the row with defaults', () async {
      final id = await createGoal(
        targetDate: DateTime(2027, 6, 30),
        linkedAccountId: accountId,
        icon: '57414',
        color: '#0B6E4F',
      );
      final goal = await db.goalsDao.getGoal(id);

      expect(goal, isNotNull);
      expect(goal!.id, id);
      expect(goal.name, 'Emergency fund');
      expect(goal.targetAmountMinor, 100000);
      expect(goal.currencyCode, 'PHP');
      expect(goal.targetDate, DateTime(2027, 6, 30));
      expect(goal.linkedAccountId, accountId);
      expect(goal.icon, '57414');
      expect(goal.color, '#0B6E4F');
      expect(goal.isArchived, isFalse);
      expect(goal.createdAt, isNotNull);
      expect(goal.updatedAt, isNotNull);
    });

    test('nullable fields default to null', () async {
      final id = await createGoal();
      final goal = await db.goalsDao.getGoal(id);

      expect(goal!.targetDate, isNull);
      expect(goal.linkedAccountId, isNull);
      expect(goal.icon, isNull);
      expect(goal.color, isNull);
    });

    test('getGoal returns null for unknown ids', () async {
      expect(await db.goalsDao.getGoal('nope'), isNull);
    });

    test('updateGoal rewrites fields and refreshes updatedAt', () async {
      final id = await createGoal();
      final before = (await db.goalsDao.getGoal(id))!.updatedAt;

      await db.goalsDao.updateGoal(
        id,
        const GoalsCompanion(name: Value('Renamed')),
      );

      final goal = await db.goalsDao.getGoal(id);
      expect(goal!.name, 'Renamed');
      expect(goal.updatedAt.isBefore(before), isFalse);
    });

    test('setGoalArchived archives and unarchives', () async {
      final id = await createGoal();

      await db.goalsDao.setGoalArchived(id, archived: true);
      expect((await db.goalsDao.getGoal(id))!.isArchived, isTrue);

      await db.goalsDao.setGoalArchived(id, archived: false);
      expect((await db.goalsDao.getGoal(id))!.isArchived, isFalse);
    });

    test('watchGoals hides archived goals by default', () async {
      final first = await createGoal(name: 'First');
      final second = await createGoal(name: 'Second');
      final archived = await createGoal(name: 'Archived');
      await db.goalsDao.setGoalArchived(archived, archived: true);

      final goals = await db.goalsDao.watchGoals().first;
      expect(goals.map((g) => g.id).toSet(), {first, second});

      final withArchived = await db.goalsDao
          .watchGoals(includeArchived: true)
          .first;
      expect(withArchived.map((g) => g.id).toSet(), {first, second, archived});
    });

    test('watchGoals orders newest first, ties broken by name', () async {
      // createdAt comes from the database clock at second precision, so
      // explicit timestamps keep this test deterministic without waiting.
      Future<void> insertRaw(String name, DateTime createdAt) => db
          .into(db.goals)
          .insert(
            GoalsCompanion.insert(
              id: const Uuid().v4(),
              name: name,
              targetAmountMinor: 1000,
              currencyCode: 'PHP',
              createdAt: Value(createdAt),
            ),
          );

      await insertRaw('Older', DateTime(2026, 1, 2));
      await insertRaw('Tied B', DateTime(2026, 1, 3));
      await insertRaw('Tied A', DateTime(2026, 1, 3));
      await insertRaw('Newer', DateTime(2026, 1, 4));

      final goals = await db.goalsDao.watchGoals().first;
      expect(goals.map((g) => g.name).toList(), [
        'Newer',
        'Tied A',
        'Tied B',
        'Older',
      ]);
    });

    test('watchGoalById emits null for unknown ids', () async {
      expect(await db.goalsDao.watchGoalById('nope').first, isNull);
    });

    test(
      'deleteGoal removes the goal and cascades its contributions',
      () async {
        final id = await createGoal();
        final otherId = await createGoal(name: 'Other');
        await db.goalsDao.addContribution(
          goalId: id,
          amountMinor: 10000,
          date: DateTime(2026, 10, 5),
        );
        await db.goalsDao.addContribution(
          goalId: otherId,
          amountMinor: 20000,
          date: DateTime(2026, 10, 5),
        );

        await db.goalsDao.deleteGoal(id);

        expect(await db.goalsDao.getGoal(id), isNull);
        expect(await db.goalsDao.getContributions(id), isEmpty);
        // The other goal and its contribution survive.
        expect(await db.goalsDao.getGoal(otherId), isNotNull);
        expect((await db.goalsDao.getContributions(otherId)).length, 1);
      },
    );
  });

  group('GoalsDao contributions', () {
    test('addContribution round-trips and strips the time component', () async {
      final goalId = await createGoal();
      final id = await db.goalsDao.addContribution(
        goalId: goalId,
        amountMinor: 25000,
        date: DateTime(2026, 10, 5, 14, 30),
        note: 'Payday',
      );

      final contribution = await db.goalsDao.getContribution(id);
      expect(contribution, isNotNull);
      expect(contribution!.goalId, goalId);
      expect(contribution.amountMinor, 25000);
      expect(contribution.date, DateTime(2026, 10, 5));
      expect(contribution.note, 'Payday');
      expect(contribution.linkedTransactionId, isNull);
    });

    test('negative amounts record withdrawals', () async {
      final goalId = await createGoal();
      final id = await db.goalsDao.addContribution(
        goalId: goalId,
        amountMinor: -5000,
        date: DateTime(2026, 10, 6),
      );

      final contribution = await db.goalsDao.getContribution(id);
      expect(contribution!.amountMinor, -5000);
    });

    test('getContribution returns null for unknown ids', () async {
      expect(await db.goalsDao.getContribution('nope'), isNull);
    });

    test('watchContributions orders by date descending', () async {
      final goalId = await createGoal();
      await db.goalsDao.addContribution(
        goalId: goalId,
        amountMinor: 1000,
        date: DateTime(2026, 10),
      );
      await db.goalsDao.addContribution(
        goalId: goalId,
        amountMinor: 2000,
        date: DateTime(2026, 10, 15),
      );
      await db.goalsDao.addContribution(
        goalId: goalId,
        amountMinor: 3000,
        date: DateTime(2026, 9, 20),
      );

      final contributions = await db.goalsDao.watchContributions(goalId).first;
      expect(contributions.map((c) => c.amountMinor).toList(), [
        2000,
        1000,
        3000,
      ]);
    });

    test('contributions are scoped to their goal', () async {
      final goalId = await createGoal();
      final otherId = await createGoal(name: 'Other');
      await db.goalsDao.addContribution(
        goalId: otherId,
        amountMinor: 9000,
        date: DateTime(2026, 10, 5),
      );

      expect(await db.goalsDao.getContributions(goalId), isEmpty);
    });

    test('updateContribution and deleteContribution', () async {
      final goalId = await createGoal();
      final id = await db.goalsDao.addContribution(
        goalId: goalId,
        amountMinor: 1000,
        date: DateTime(2026, 10, 5),
      );

      await db.goalsDao.updateContribution(
        id,
        const GoalContributionsCompanion(amountMinor: Value(1500)),
      );
      expect((await db.goalsDao.getContribution(id))!.amountMinor, 1500);

      await db.goalsDao.deleteContribution(id);
      expect(await db.goalsDao.getContribution(id), isNull);
    });

    test(
      'detachTransaction nulls the link but keeps the contribution',
      () async {
        final goalId = await createGoal();
        final transactionId = await createTransaction();
        final id = await db.goalsDao.addContribution(
          goalId: goalId,
          amountMinor: 5000,
          date: DateTime(2026, 10, 5),
          linkedTransactionId: transactionId,
        );

        await db.goalsDao.detachTransaction(transactionId);

        final contribution = await db.goalsDao.getContribution(id);
        expect(contribution, isNotNull);
        expect(contribution!.linkedTransactionId, isNull);
        // The amount and date survive the detach.
        expect(contribution.amountMinor, 5000);

        // Detaching an unknown transaction id is a no-op.
        await db.goalsDao.detachTransaction('nope');
      },
    );
  });

  group('GoalsDao watchGoalsWithSaved', () {
    test('sums signed contributions per goal; empty goals read 0', () async {
      final fundedId = await createGoal(name: 'Funded');
      final emptyId = await createGoal(name: 'Empty');
      await db.goalsDao.addContribution(
        goalId: fundedId,
        amountMinor: 10000,
        date: DateTime(2026, 10, 5),
      );
      await db.goalsDao.addContribution(
        goalId: fundedId,
        amountMinor: -2500,
        date: DateTime(2026, 10, 6),
      );
      await db.goalsDao.addContribution(
        goalId: fundedId,
        amountMinor: 5000,
        date: DateTime(2026, 10, 7),
      );

      final views = await db.goalsDao.watchGoalsWithSaved().first;
      final byId = {for (final v in views) v.goal.id: v};

      expect(byId[fundedId]!.savedMinor, 12500);
      expect(byId[emptyId]!.savedMinor, 0);
      expect(byId[fundedId]!.goal.name, 'Funded');
    });

    test('emits updates when contributions change', () async {
      final goalId = await createGoal();

      final stream = db.goalsDao.watchGoalsWithSaved();
      expect((await stream.first).single.savedMinor, 0);

      await db.goalsDao.addContribution(
        goalId: goalId,
        amountMinor: 7000,
        date: DateTime(2026, 10, 5),
      );
      expect((await stream.first).single.savedMinor, 7000);
    });

    test('hides archived goals by default', () async {
      final id = await createGoal(name: 'Archived');
      await db.goalsDao.addContribution(
        goalId: id,
        amountMinor: 1000,
        date: DateTime(2026, 10, 5),
      );
      await db.goalsDao.setGoalArchived(id, archived: true);

      expect(await db.goalsDao.watchGoalsWithSaved().first, isEmpty);
      final withArchived = await db.goalsDao
          .watchGoalsWithSaved(includeArchived: true)
          .first;
      expect(withArchived.single.savedMinor, 1000);
    });
  });
}
