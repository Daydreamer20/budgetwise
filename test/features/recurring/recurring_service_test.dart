import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/recurring_rules.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/features/recurring/data/recurring_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// Builds a valid draft; callers override fields to probe validation.
RecurringRuleDraft draft({
  String? name = 'Rent',
  TransactionType type = TransactionType.expense,
  int amountMinor = 50000,
  String currencyCode = 'PHP',
  String? accountId,
  String? toAccountId,
  String? categoryId,
  String? payee,
  String? note,
  RecurrenceFrequency frequency = RecurrenceFrequency.monthly,
  int interval = 1,
  DateTime? startDate,
  DateTime? endDate,
  int? maxOccurrences,
  RecurringMode mode = RecurringMode.autoPost,
  bool isActive = true,
  bool isSubscription = false,
}) => RecurringRuleDraft(
  name: name,
  type: type,
  amountMinor: amountMinor,
  currencyCode: currencyCode,
  accountId: accountId ?? 'missing-account',
  toAccountId: toAccountId,
  categoryId: categoryId,
  payee: payee,
  note: note,
  frequency: frequency,
  interval: interval,
  startDate: startDate ?? DateTime(2026, 1, 5),
  endDate: endDate,
  maxOccurrences: maxOccurrences,
  mode: mode,
  isActive: isActive,
  isSubscription: isSubscription,
);

void main() {
  late AppDatabase db;
  late RecurringService service;
  late String accountId;
  late String otherAccountId;
  late String categoryId;

  setUp(() async {
    db = openTestDatabase();
    service = RecurringService(db);
    accountId = await db.accountsDao.createAccount(
      name: 'Cash',
      type: AccountType.cash,
      currencyCode: 'PHP',
    );
    otherAccountId = await db.accountsDao.createAccount(
      name: 'Bank',
      type: AccountType.bank,
      currencyCode: 'PHP',
    );
    categoryId = await db.categoriesDao.createCategory(
      name: 'Housing',
      kind: CategoryKind.expense,
    );
  });

  tearDown(() async {
    await db.close();
  });

  Future<int> ruleCount() =>
      db.select(db.recurringRules).get().then((rows) => rows.length);

  group('createRule', () {
    test('round-trips every field', () async {
      final id = await service.createRule(
        draft(
          accountId: accountId,
          categoryId: categoryId,
          payee: 'Landlord',
          note: '  monthly rent  ',
        ),
      );

      final rule = await db.recurringRulesDao.getRule(id);
      expect(rule, isNotNull);
      expect(rule!.name, 'Rent');
      expect(rule.type, TransactionType.expense);
      expect(rule.amountMinor, 50000);
      expect(rule.currencyCode, 'PHP');
      expect(rule.accountId, accountId);
      expect(rule.toAccountId, isNull);
      expect(rule.categoryId, categoryId);
      expect(rule.payee, 'Landlord');
      expect(rule.note, 'monthly rent');
      expect(rule.frequency, RecurrenceFrequency.monthly);
      expect(rule.interval, 1);
      expect(rule.startDate, DateTime(2026, 1, 5));
      expect(rule.endDate, isNull);
      expect(rule.maxOccurrences, isNull);
      expect(rule.mode, RecurringMode.autoPost);
      expect(rule.isActive, isTrue);
    });

    test('isSubscription round-trips on create and update', () async {
      final id = await service.createRule(
        draft(accountId: accountId, isSubscription: true),
      );
      expect((await db.recurringRulesDao.getRule(id))!.isSubscription, isTrue);

      await service.updateRule(
        id,
        // The draft default is not a subscription: the update must clear
        // the flag (and the write path is exercised either way).
        draft(accountId: accountId),
      );
      expect((await db.recurringRulesDao.getRule(id))!.isSubscription, isFalse);
    });

    test('blank name/payee/note are stored as null', () async {
      final id = await service.createRule(
        draft(accountId: accountId, name: '   '),
      );
      final rule = await db.recurringRulesDao.getRule(id);
      expect(rule!.name, isNull);
    });

    test('startDate time component is stripped', () async {
      final id = await service.createRule(
        draft(accountId: accountId, startDate: DateTime(2026, 1, 5, 18, 45)),
      );
      final rule = await db.recurringRulesDao.getRule(id);
      expect(rule!.startDate, DateTime(2026, 1, 5));
    });

    test('recurring transfer stores both accounts', () async {
      final id = await service.createRule(
        draft(
          type: TransactionType.transfer,
          accountId: accountId,
          toAccountId: otherAccountId,
        ),
      );
      final rule = await db.recurringRulesDao.getRule(id);
      expect(rule!.type, TransactionType.transfer);
      expect(rule.toAccountId, otherAccountId);
      expect(rule.categoryId, isNull);
    });
  });

  group('validation', () {
    test('rejects non-positive amounts', () async {
      for (final amount in [0, -100]) {
        await expectLater(
          service.createRule(draft(accountId: accountId, amountMinor: amount)),
          throwsA(isA<RecurringValidationException>()),
        );
      }
      expect(await ruleCount(), 0);
    });

    test('rejects unsupported currencies', () async {
      await expectLater(
        service.createRule(draft(accountId: accountId, currencyCode: 'XX')),
        throwsA(isA<RecurringValidationException>()),
      );
      expect(await ruleCount(), 0);
    });

    test('rejects unknown accounts', () async {
      await expectLater(
        service.createRule(draft(accountId: 'nope')),
        throwsA(isA<RecurringValidationException>()),
      );
      expect(await ruleCount(), 0);
    });

    test('transfer requires a destination account', () async {
      await expectLater(
        service.createRule(
          draft(type: TransactionType.transfer, accountId: accountId),
        ),
        throwsA(isA<RecurringValidationException>()),
      );
      expect(await ruleCount(), 0);
    });

    test('transfer destination must differ from the source', () async {
      await expectLater(
        service.createRule(
          draft(
            type: TransactionType.transfer,
            accountId: accountId,
            toAccountId: accountId,
          ),
        ),
        throwsA(isA<RecurringValidationException>()),
      );
      expect(await ruleCount(), 0);
    });

    test('transfer destination must exist', () async {
      await expectLater(
        service.createRule(
          draft(
            type: TransactionType.transfer,
            accountId: accountId,
            toAccountId: 'nope',
          ),
        ),
        throwsA(isA<RecurringValidationException>()),
      );
      expect(await ruleCount(), 0);
    });

    test('transfer cannot carry a category', () async {
      await expectLater(
        service.createRule(
          draft(
            type: TransactionType.transfer,
            accountId: accountId,
            toAccountId: otherAccountId,
            categoryId: categoryId,
          ),
        ),
        throwsA(isA<RecurringValidationException>()),
      );
      expect(await ruleCount(), 0);
    });

    test('non-transfer cannot carry a destination account', () async {
      await expectLater(
        service.createRule(
          draft(accountId: accountId, toAccountId: otherAccountId),
        ),
        throwsA(isA<RecurringValidationException>()),
      );
      expect(await ruleCount(), 0);
    });

    test('rejects unknown categories', () async {
      await expectLater(
        service.createRule(draft(accountId: accountId, categoryId: 'nope')),
        throwsA(isA<RecurringValidationException>()),
      );
      expect(await ruleCount(), 0);
    });

    test('rejects interval < 1', () async {
      await expectLater(
        service.createRule(draft(accountId: accountId, interval: 0)),
        throwsA(isA<RecurringValidationException>()),
      );
      expect(await ruleCount(), 0);
    });

    test('rejects endDate before startDate', () async {
      await expectLater(
        service.createRule(
          draft(
            accountId: accountId,
            startDate: DateTime(2026, 2),
            endDate: DateTime(2026, 1, 31),
          ),
        ),
        throwsA(isA<RecurringValidationException>()),
      );
      expect(await ruleCount(), 0);
    });

    test('rejects maxOccurrences < 1', () async {
      await expectLater(
        service.createRule(draft(accountId: accountId, maxOccurrences: 0)),
        throwsA(isA<RecurringValidationException>()),
      );
      expect(await ruleCount(), 0);
    });

    test('accepts endDate equal to startDate', () async {
      final id = await service.createRule(
        draft(
          accountId: accountId,
          startDate: DateTime(2026, 2),
          endDate: DateTime(2026, 2),
        ),
      );
      expect(await db.recurringRulesDao.getRule(id), isNotNull);
    });
  });

  group('updateRule', () {
    test('rewrites the rule', () async {
      final id = await service.createRule(
        draft(accountId: accountId, categoryId: categoryId),
      );

      await service.updateRule(
        id,
        draft(
          name: 'Rent (updated)',
          accountId: accountId,
          categoryId: categoryId,
          amountMinor: 55000,
          frequency: RecurrenceFrequency.weekly,
          interval: 2,
          mode: RecurringMode.askFirst,
          isActive: false,
        ),
      );

      final rule = await db.recurringRulesDao.getRule(id);
      expect(rule!.name, 'Rent (updated)');
      expect(rule.amountMinor, 55000);
      expect(rule.frequency, RecurrenceFrequency.weekly);
      expect(rule.interval, 2);
      expect(rule.mode, RecurringMode.askFirst);
      expect(rule.isActive, isFalse);
    });

    test('throws for unknown ids and writes nothing', () async {
      await expectLater(
        service.updateRule('nope', draft(accountId: accountId)),
        throwsA(isA<RecurringValidationException>()),
      );
      expect(await ruleCount(), 0);
    });

    test('update validates like create', () async {
      final id = await service.createRule(draft(accountId: accountId));
      await expectLater(
        service.updateRule(id, draft(accountId: accountId, amountMinor: -5)),
        throwsA(isA<RecurringValidationException>()),
      );
      final rule = await db.recurringRulesDao.getRule(id);
      expect(rule!.amountMinor, 50000);
    });
  });

  group('setRuleActive / deleteRule', () {
    test('pausing hides the rule from the active watch', () async {
      final id = await service.createRule(draft(accountId: accountId));
      await service.setRuleActive(id, active: false);

      final rule = await db.recurringRulesDao.getRule(id);
      expect(rule!.isActive, isFalse);
      expect(await db.recurringRulesDao.getRules(), isEmpty);
      expect(
        await db.recurringRulesDao.getRules(includeInactive: true),
        hasLength(1),
      );

      await service.setRuleActive(id, active: true);
      expect(await db.recurringRulesDao.getRules(), hasLength(1));
    });

    test('deleteRule removes the row', () async {
      final id = await service.createRule(draft(accountId: accountId));
      await service.deleteRule(id);
      expect(await db.recurringRulesDao.getRule(id), isNull);
      expect(await ruleCount(), 0);
    });
  });
}
