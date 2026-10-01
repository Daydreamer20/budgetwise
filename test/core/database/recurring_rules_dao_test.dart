import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/recurring_rules.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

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

  Future<String> createRule({
    String? name = 'Rule',
    DateTime? startDate,
    bool isActive = true,
  }) => db.recurringRulesDao.createRule(
    name: name,
    type: TransactionType.expense,
    amountMinor: 1000,
    currencyCode: 'PHP',
    accountId: accountId,
    frequency: RecurrenceFrequency.monthly,
    startDate: startDate ?? DateTime(2026, 1, 5),
    mode: RecurringMode.autoPost,
    isActive: isActive,
  );

  group('RecurringRulesDao', () {
    test('createRule round-trips the row with defaults', () async {
      final id = await createRule();
      final rule = await db.recurringRulesDao.getRule(id);

      expect(rule, isNotNull);
      expect(rule!.id, id);
      expect(rule.name, 'Rule');
      expect(rule.type, TransactionType.expense);
      expect(rule.amountMinor, 1000);
      expect(rule.currencyCode, 'PHP');
      expect(rule.accountId, accountId);
      expect(rule.toAccountId, isNull);
      expect(rule.categoryId, isNull);
      expect(rule.frequency, RecurrenceFrequency.monthly);
      expect(rule.interval, 1);
      expect(rule.startDate, DateTime(2026, 1, 5));
      expect(rule.mode, RecurringMode.autoPost);
      expect(rule.isActive, isTrue);
      expect(rule.createdAt, isNotNull);
      expect(rule.updatedAt, isNotNull);
    });

    test('getRule returns null for unknown ids', () async {
      expect(await db.recurringRulesDao.getRule('nope'), isNull);
    });

    test('watchRules orders by start date, then name', () async {
      await createRule(name: 'B', startDate: DateTime(2026, 3));
      await createRule(name: 'A', startDate: DateTime(2026, 3));
      await createRule(name: 'C', startDate: DateTime(2026));

      final rules = await db.recurringRulesDao.watchRules().first;
      expect(rules.map((r) => r.name).toList(), ['C', 'A', 'B']);
    });

    test('watchRules excludes inactive rules by default', () async {
      await createRule(name: 'Active');
      await createRule(name: 'Paused', isActive: false);

      expect(
        (await db.recurringRulesDao.watchRules().first)
            .map((r) => r.name)
            .toList(),
        ['Active'],
      );
      expect(
        (await db.recurringRulesDao.watchRules(includeInactive: true).first)
            .map((r) => r.name)
            .toList(),
        ['Active', 'Paused'],
      );
    });

    test('watchActiveRules only emits active rules', () async {
      await createRule(name: 'Active');
      await createRule(name: 'Paused', isActive: false);

      final rules = await db.recurringRulesDao.watchActiveRules().first;
      expect(rules, hasLength(1));
      expect(rules.single.name, 'Active');
    });

    test(
      'watchRuleById emits null for unknown ids, the rule when present',
      () async {
        expect(await db.recurringRulesDao.watchRuleById('nope').first, isNull);

        final id = await createRule();
        final rule = await db.recurringRulesDao.watchRuleById(id).first;
        expect(rule, isNotNull);
        expect(rule!.id, id);
      },
    );

    test('updateRule rewrites fields and refreshes updatedAt', () async {
      final id = await createRule();
      final before = (await db.recurringRulesDao.getRule(id))!;

      await db.recurringRulesDao.updateRule(
        id,
        const RecurringRulesCompanion(
          name: Value('Renamed'),
          amountMinor: Value(2500),
        ),
      );

      final after = (await db.recurringRulesDao.getRule(id))!;
      expect(after.name, 'Renamed');
      expect(after.amountMinor, 2500);
      expect(after.type, before.type);
      expect(
        after.updatedAt.isAfter(before.updatedAt) ||
            after.updatedAt.isAtSameMomentAs(before.updatedAt),
        isTrue,
      );
    });

    test('setRuleActive toggles the flag', () async {
      final id = await createRule();
      await db.recurringRulesDao.setRuleActive(id, active: false);
      expect((await db.recurringRulesDao.getRule(id))!.isActive, isFalse);
      await db.recurringRulesDao.setRuleActive(id, active: true);
      expect((await db.recurringRulesDao.getRule(id))!.isActive, isTrue);
    });

    test('isSubscription defaults to false and round-trips', () async {
      final id = await createRule();
      expect((await db.recurringRulesDao.getRule(id))!.isSubscription, isFalse);

      final flaggedId = await db.recurringRulesDao.createRule(
        type: TransactionType.expense,
        amountMinor: 1000,
        currencyCode: 'PHP',
        accountId: accountId,
        frequency: RecurrenceFrequency.monthly,
        startDate: DateTime(2026, 1, 5),
        mode: RecurringMode.autoPost,
        isSubscription: true,
      );
      expect(
        (await db.recurringRulesDao.getRule(flaggedId))!.isSubscription,
        isTrue,
      );
    });

    test('setRuleSubscription toggles the flag', () async {
      final id = await createRule();
      await db.recurringRulesDao.setRuleSubscription(id, isSubscription: true);
      expect((await db.recurringRulesDao.getRule(id))!.isSubscription, isTrue);
      await db.recurringRulesDao.setRuleSubscription(id, isSubscription: false);
      expect((await db.recurringRulesDao.getRule(id))!.isSubscription, isFalse);
    });

    test('deleteRule removes the row', () async {
      final id = await createRule();
      await db.recurringRulesDao.deleteRule(id);
      expect(await db.recurringRulesDao.getRule(id), isNull);
    });
  });
}
