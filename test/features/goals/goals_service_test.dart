import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/features/goals/data/goals_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

void main() {
  late AppDatabase db;
  late GoalsService service;
  late String accountId;

  setUp(() async {
    db = openTestDatabase();
    service = GoalsService(db);
    accountId = await db.accountsDao.createAccount(
      name: 'Cash',
      type: AccountType.cash,
      currencyCode: 'PHP',
    );
  });

  tearDown(() async {
    await db.close();
  });

  GoalDraft goalDraft({
    String name = 'Emergency fund',
    int targetAmountMinor = 100000,
    String currencyCode = 'PHP',
    DateTime? targetDate,
    String? linkedAccountId,
    String? icon,
    String? color,
  }) => GoalDraft(
    name: name,
    targetAmountMinor: targetAmountMinor,
    currencyCode: currencyCode,
    targetDate: targetDate,
    linkedAccountId: linkedAccountId,
    icon: icon,
    color: color,
  );

  Future<String> createGoal({int targetAmountMinor = 100000}) =>
      service.createGoal(goalDraft(targetAmountMinor: targetAmountMinor));

  ContributionDraft contributionDraft(
    String goalId, {
    int amountMinor = 5000,
    DateTime? date,
    String? note,
    String? linkedTransactionId,
  }) => ContributionDraft(
    goalId: goalId,
    amountMinor: amountMinor,
    date: date ?? DateTime(2026, 10),
    note: note,
    linkedTransactionId: linkedTransactionId,
  );

  Future<String> createTransaction({
    String currencyCode = 'PHP',
    int amountMinor = 5000,
  }) => db.transactionsDao.createTransaction(
    type: TransactionType.expense,
    amountMinor: amountMinor,
    currencyCode: currencyCode,
    accountId: accountId,
    occurredAt: DateTime(2026, 10, 5),
  );

  group('createGoal validation', () {
    test('rejects a blank name', () async {
      await expectLater(
        service.createGoal(goalDraft(name: '  ')),
        throwsA(isA<GoalValidationException>()),
      );
    });

    test('rejects a non-positive target', () async {
      await expectLater(
        service.createGoal(goalDraft(targetAmountMinor: 0)),
        throwsA(isA<GoalValidationException>()),
      );
      await expectLater(
        service.createGoal(goalDraft(targetAmountMinor: -100)),
        throwsA(isA<GoalValidationException>()),
      );
    });

    test('rejects an unsupported currency', () async {
      await expectLater(
        service.createGoal(goalDraft(currencyCode: 'XXX')),
        throwsA(isA<GoalValidationException>()),
      );
    });

    test('rejects a non-numeric icon codepoint', () async {
      await expectLater(
        service.createGoal(goalDraft(icon: 'not-a-number')),
        throwsA(isA<GoalValidationException>()),
      );
    });

    test('rejects a malformed color hex', () async {
      await expectLater(
        service.createGoal(goalDraft(color: 'red')),
        throwsA(isA<GoalValidationException>()),
      );
      await expectLater(
        service.createGoal(goalDraft(color: '#FFF')),
        throwsA(isA<GoalValidationException>()),
      );
    });

    test('rejects an unknown linked account', () async {
      await expectLater(
        service.createGoal(goalDraft(linkedAccountId: 'nope')),
        throwsA(isA<GoalValidationException>()),
      );
    });

    test('accepts a fully-specified goal', () async {
      final id = await service.createGoal(
        goalDraft(
          targetDate: DateTime(2027, 6, 30),
          linkedAccountId: accountId,
          icon: '57414',
          color: '#0B6E4F',
        ),
      );

      final goal = await db.goalsDao.getGoal(id);
      expect(goal, isNotNull);
      expect(goal!.name, 'Emergency fund');
      expect(goal.targetAmountMinor, 100000);
      expect(goal.isArchived, isFalse);
      expect(goal.linkedAccountId, accountId);
    });
  });

  group('addContribution validation', () {
    test('rejects a zero amount', () async {
      final goalId = await createGoal();
      await expectLater(
        service.addContribution(contributionDraft(goalId, amountMinor: 0)),
        throwsA(isA<GoalValidationException>()),
      );
    });

    test('rejects an unknown goal', () async {
      await expectLater(
        service.addContribution(contributionDraft('nope')),
        throwsA(isA<GoalValidationException>()),
      );
    });

    test('rejects a missing linked transaction', () async {
      final goalId = await createGoal();
      await expectLater(
        service.addContribution(
          contributionDraft(goalId, linkedTransactionId: 'nope'),
        ),
        throwsA(isA<GoalValidationException>()),
      );
    });

    test('rejects a soft-deleted linked transaction', () async {
      final goalId = await createGoal();
      final txId = await createTransaction();
      await db.transactionsDao.softDeleteTransaction(txId);

      await expectLater(
        service.addContribution(
          contributionDraft(goalId, linkedTransactionId: txId),
        ),
        throwsA(isA<GoalValidationException>()),
      );
    });

    test('rejects a currency-mismatched linked transaction', () async {
      final goalId = await createGoal();
      final txId = await createTransaction(currencyCode: 'USD');

      await expectLater(
        service.addContribution(
          contributionDraft(goalId, linkedTransactionId: txId),
        ),
        throwsA(isA<GoalValidationException>()),
      );
    });

    test('rejects a withdrawal larger than the saved total', () async {
      final goalId = await createGoal();
      await service.addContribution(contributionDraft(goalId));

      await expectLater(
        service.addContribution(contributionDraft(goalId, amountMinor: -6000)),
        throwsA(isA<GoalValidationException>()),
      );
      // Withdrawing exactly the saved total is allowed.
      await service.addContribution(
        contributionDraft(goalId, amountMinor: -5000),
      );
    });

    test('a failed insert leaves zero rows behind', () async {
      final goalId = await createGoal();
      await expectLater(
        service.addContribution(
          contributionDraft(goalId, linkedTransactionId: 'nope'),
        ),
        throwsA(isA<GoalValidationException>()),
      );

      expect(await db.goalsDao.getContributions(goalId), isEmpty);
    });

    test('records contributions and withdrawals with links', () async {
      final goalId = await createGoal();
      final txId = await createTransaction();
      await service.addContribution(
        contributionDraft(
          goalId,
          amountMinor: 20000,
          note: 'Payday',
          linkedTransactionId: txId,
        ),
      );
      await service.addContribution(
        contributionDraft(goalId, amountMinor: -5000),
      );

      final contributions = await db.goalsDao.getContributions(goalId);
      expect(contributions, hasLength(2));
      expect(
        contributions.map((c) => c.amountMinor).reduce((a, b) => a + b),
        15000,
      );
      expect(
        contributions.firstWhere((c) => c.amountMinor == 20000).note,
        'Payday',
      );
      expect(
        contributions
            .firstWhere((c) => c.amountMinor == 20000)
            .linkedTransactionId,
        txId,
      );
    });
  });

  group('updateContribution', () {
    test('rejects moving an entry to another goal', () async {
      final goalA = await createGoal();
      final goalB = await createGoal();
      final id = await service.addContribution(contributionDraft(goalA));

      await expectLater(
        service.updateContribution(id, contributionDraft(goalB)),
        throwsA(isA<GoalValidationException>()),
      );
    });

    test('editing a withdrawal cannot fail its own cap', () async {
      final goalId = await createGoal();
      await service.addContribution(contributionDraft(goalId));
      final withdrawalId = await service.addContribution(
        contributionDraft(goalId, amountMinor: -5000),
      );

      // Rewriting the same withdrawal (saved excluding it is 5000, the
      // withdrawal is 5000) must succeed.
      await service.updateContribution(
        withdrawalId,
        contributionDraft(goalId, amountMinor: -5000, note: 'edited'),
      );

      final updated = await db.goalsDao.getContribution(withdrawalId);
      expect(updated!.note, 'edited');
    });

    test('growing a withdrawal past the cap fails', () async {
      final goalId = await createGoal();
      await service.addContribution(contributionDraft(goalId));
      final withdrawalId = await service.addContribution(
        contributionDraft(goalId, amountMinor: -1000),
      );

      await expectLater(
        service.updateContribution(
          withdrawalId,
          contributionDraft(goalId, amountMinor: -6000),
        ),
        throwsA(isA<GoalValidationException>()),
      );
    });
  });

  group('goal lifecycle', () {
    test('setGoalArchived toggles the flag', () async {
      final goalId = await createGoal();
      await service.setGoalArchived(goalId, archived: true);
      expect((await db.goalsDao.getGoal(goalId))!.isArchived, isTrue);
      await service.setGoalArchived(goalId, archived: false);
      expect((await db.goalsDao.getGoal(goalId))!.isArchived, isFalse);
    });

    test('deleteGoal removes the goal and its contributions', () async {
      final goalId = await createGoal();
      await service.addContribution(contributionDraft(goalId));

      await service.deleteGoal(goalId);

      expect(await db.goalsDao.getGoal(goalId), isNull);
      expect(await db.goalsDao.getContributions(goalId), isEmpty);
    });

    test('updateGoal validates like createGoal', () async {
      final goalId = await createGoal();
      await expectLater(
        service.updateGoal(goalId, goalDraft(targetAmountMinor: 0)),
        throwsA(isA<GoalValidationException>()),
      );
      await service.updateGoal(
        goalId,
        goalDraft(name: 'Renamed', targetAmountMinor: 200000),
      );
      final goal = (await db.goalsDao.getGoal(goalId))!;
      expect(goal.name, 'Renamed');
      expect(goal.targetAmountMinor, 200000);
    });
  });
}
