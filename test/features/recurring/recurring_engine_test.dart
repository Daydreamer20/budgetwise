import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/recurring_rules.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/recurring/data/recurring_engine.dart';
import 'package:budgetwise/features/recurring/data/recurring_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// Builds a valid rule draft; callers override fields per test.
RecurringRuleDraft ruleDraft({
  String? name = 'Rent',
  TransactionType type = TransactionType.expense,
  int amountMinor = 50000,
  String currencyCode = 'PHP',
  String? accountId,
  String? toAccountId,
  String? categoryId,
  String? payee = 'Landlord',
  String? note,
  RecurrenceFrequency frequency = RecurrenceFrequency.daily,
  int interval = 1,
  DateTime? startDate,
  DateTime? endDate,
  int? maxOccurrences,
  RecurringMode mode = RecurringMode.autoPost,
  bool isActive = true,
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
  startDate: startDate ?? DateTime(2026, 9, 28),
  endDate: endDate,
  maxOccurrences: maxOccurrences,
  mode: mode,
  isActive: isActive,
);

void main() {
  late AppDatabase db;
  late RecurringService service;
  late RecurringEngine engine;
  late String accountId;
  late String otherAccountId;
  late String categoryId;

  setUp(() async {
    db = openTestDatabase();
    service = RecurringService(db);
    engine = RecurringEngine(db);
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

  Future<String> autoPostRule({
    DateTime? startDate,
    DateTime? endDate,
    int? maxOccurrences,
    bool isActive = true,
  }) => service.createRule(
    ruleDraft(
      accountId: accountId,
      categoryId: categoryId,
      startDate: startDate,
      endDate: endDate,
      maxOccurrences: maxOccurrences,
      isActive: isActive,
    ),
  );

  group('auto-post catch-up', () {
    test('posts exactly the missed occurrences with template fields', () async {
      final ruleId = await autoPostRule(startDate: DateTime(2026, 9, 28));
      // now carries a time component: occurrences are date-level.
      final run = await engine.runCatchUp(now: DateTime(2026, 10, 1, 15, 30));

      expect(run.postedCount, 4);
      expect(run.pendingCount, 0);

      final rows = await db.transactionsDao.getTransactions();
      expect(rows.map((t) => t.dueDate), [
        DateTime(2026, 9, 28),
        DateTime(2026, 9, 29),
        DateTime(2026, 9, 30),
        DateTime(2026, 10),
      ]);
      for (final t in rows) {
        expect(t.recurringRuleId, ruleId);
        expect(t.occurredAt, t.dueDate);
        expect(t.type, TransactionType.expense);
        expect(t.amountMinor, 50000);
        expect(t.currencyCode, 'PHP');
        expect(t.accountId, accountId);
        expect(t.categoryId, categoryId);
        expect(t.payee, 'Landlord');
      }
    });

    test('a single missed day posts exactly one transaction', () async {
      await autoPostRule(startDate: DateTime(2026, 10));
      final run = await engine.runCatchUp(now: DateTime(2026, 10, 1, 8));

      expect(run.postedCount, 1);
      final rows = await db.transactionsDao.getTransactions();
      expect(rows, hasLength(1));
      expect(rows.single.dueDate, DateTime(2026, 10));
    });

    test('re-running the engine is a no-op', () async {
      await autoPostRule(startDate: DateTime(2026, 9, 28));
      final now = DateTime(2026, 10, 1, 15, 30);
      await engine.runCatchUp(now: now);

      final second = await engine.runCatchUp(now: now);
      expect(second.postedCount, 0);
      expect(await db.transactionsDao.getTransactions(), hasLength(4));
    });

    test('a future startDate posts nothing', () async {
      await autoPostRule(startDate: DateTime(2026, 10, 5));
      final run = await engine.runCatchUp(now: DateTime(2026, 10));

      expect(run.postedCount, 0);
      expect(await db.transactionsDao.getTransactions(), isEmpty);
    });

    test('maxOccurrences bounds catch-up', () async {
      await autoPostRule(startDate: DateTime(2026, 9, 26), maxOccurrences: 2);
      final run = await engine.runCatchUp(now: DateTime(2026, 10));

      expect(run.postedCount, 2);
      final rows = await db.transactionsDao.getTransactions();
      expect(rows.map((t) => t.dueDate), [
        DateTime(2026, 9, 26),
        DateTime(2026, 9, 27),
      ]);
      // A later run still posts nothing: the schedule is exhausted.
      final again = await engine.runCatchUp(now: DateTime(2026, 10, 10));
      expect(again.postedCount, 0);
      expect(await db.transactionsDao.getTransactions(), hasLength(2));
    });

    test('endDate bounds catch-up (inclusive)', () async {
      await autoPostRule(
        startDate: DateTime(2026, 9, 26),
        endDate: DateTime(2026, 9, 29),
      );
      final run = await engine.runCatchUp(now: DateTime(2026, 10));

      expect(run.postedCount, 4);
      expect(
        (await db.transactionsDao.getTransactions()).map((t) => t.dueDate),
        [
          DateTime(2026, 9, 26),
          DateTime(2026, 9, 27),
          DateTime(2026, 9, 28),
          DateTime(2026, 9, 29),
        ],
      );
    });

    test('disabled rules are ignored', () async {
      await autoPostRule(startDate: DateTime(2026, 9, 28), isActive: false);
      final run = await engine.runCatchUp(now: DateTime(2026, 10));

      expect(run.postedCount, 0);
      expect(run.pendingCount, 0);
      expect(await db.transactionsDao.getTransactions(), isEmpty);
    });

    test(
      'a soft-deleted posting still marks the occurrence processed',
      () async {
        await autoPostRule(startDate: DateTime(2026, 9, 30));
        final now = DateTime(2026, 10);
        await engine.runCatchUp(now: now);

        final rows = await db.transactionsDao.getTransactions();
        expect(rows, hasLength(2));
        await db.transactionsDao.softDeleteTransaction(rows.first.id);

        final again = await engine.runCatchUp(now: now);
        expect(again.postedCount, 0);
        // Both due dates are still recorded as posted (deleted included).
        expect(
          await db.transactionsDao.getPostedDueDates(
            rows.first.recurringRuleId!,
          ),
          [DateTime(2026, 9, 30), DateTime(2026, 10)],
        );
      },
    );

    test('same-currency recurring transfer posts both legs', () async {
      await service.createRule(
        ruleDraft(
          type: TransactionType.transfer,
          accountId: accountId,
          toAccountId: otherAccountId,
          payee: null,
          startDate: DateTime(2026, 9, 30),
        ),
      );
      final run = await engine.runCatchUp(now: DateTime(2026, 10));

      expect(run.postedCount, 2);
      final rows = await db.transactionsDao.getTransactions();
      expect(rows, hasLength(2));
      for (final t in rows) {
        expect(t.type, TransactionType.transfer);
        expect(t.accountId, accountId);
        expect(t.toAccountId, otherAccountId);
        expect(t.categoryId, isNull);
      }
    });

    test(
      'cross-currency recurring transfer is skipped, never posted',
      () async {
        final usdAccount = await db.accountsDao.createAccount(
          name: 'USD savings',
          type: AccountType.bank,
          currencyCode: 'USD',
        );
        await service.createRule(
          ruleDraft(
            type: TransactionType.transfer,
            accountId: accountId,
            toAccountId: usdAccount,
            payee: null,
            startDate: DateTime(2026, 9, 30),
          ),
        );
        // Must not throw, and must not post a rate-less transfer that would
        // break balance math.
        final run = await engine.runCatchUp(now: DateTime(2026, 10));

        expect(run.postedCount, 0);
        expect(await db.transactionsDao.getTransactions(), isEmpty);
      },
    );
  });

  group('double-open race', () {
    test('two concurrent runs create exactly one row per occurrence', () async {
      await autoPostRule(startDate: DateTime(2026, 9, 28));
      final now = DateTime(2026, 10, 1, 15, 30);

      final results = await Future.wait([
        RecurringEngine(db).runCatchUp(now: now),
        RecurringEngine(db).runCatchUp(now: now),
      ]);

      // Exactly one winner per occurrence across both runs.
      expect(results[0].postedCount + results[1].postedCount, 4);
      final rows = await db.transactionsDao.getTransactions();
      expect(rows, hasLength(4));
      expect(rows.map((t) => t.dueDate).toSet(), {
        DateTime(2026, 9, 28),
        DateTime(2026, 9, 29),
        DateTime(2026, 9, 30),
        DateTime(2026, 10),
      });
    });

    test(
      'concurrent occurrence inserts for one rule+date yield one row',
      () async {
        final ruleId = await autoPostRule(startDate: DateTime(2026, 10));
        final day = DateTime(2026, 10);

        Future<bool> insert() => db.transactionsDao.insertRecurringOccurrence(
          type: TransactionType.expense,
          amountMinor: 50000,
          currencyCode: 'PHP',
          accountId: accountId,
          categoryId: categoryId,
          dueDate: day,
          recurringRuleId: ruleId,
        );
        final results = await Future.wait([insert(), insert()]);

        // Exactly one caller won the race.
        expect(results.where((won) => won), hasLength(1));
        expect(await db.transactionsDao.getPostedDueDates(ruleId), [day]);
      },
    );
  });

  group('ask-first', () {
    Future<String> askFirstRule({DateTime? startDate}) => service.createRule(
      ruleDraft(
        accountId: accountId,
        categoryId: categoryId,
        startDate: startDate ?? DateTime(2026, 9, 29),
        mode: RecurringMode.askFirst,
      ),
    );

    test('surfaces pendings without posting', () async {
      final ruleId = await askFirstRule();
      final now = DateTime(2026, 10, 1, 9);

      final run = await engine.runCatchUp(now: now);
      expect(run.postedCount, 0);
      expect(run.pendingCount, 3);
      expect(await db.transactionsDao.getTransactions(), isEmpty);

      final pendings = await engine.pendingConfirmations(now: now);
      expect(pendings.map((p) => p.dueDate), [
        DateTime(2026, 9, 29),
        DateTime(2026, 9, 30),
        DateTime(2026, 10),
      ]);
      for (final p in pendings) {
        expect(p.rule.id, ruleId);
      }
    });

    test(
      'confirm posts the occurrence; double confirm stays idempotent',
      () async {
        await askFirstRule(startDate: DateTime(2026, 9, 30));
        final now = DateTime(2026, 10, 1, 9);
        final pendings = await engine.pendingConfirmations(now: now);
        expect(pendings, hasLength(2));

        expect(
          await engine.postOccurrence(
            rule: pendings.first.rule,
            dueDate: pendings.first.dueDate,
          ),
          isTrue,
        );
        // A second confirm of the same occurrence is a no-op.
        expect(
          await engine.postOccurrence(
            rule: pendings.first.rule,
            dueDate: pendings.first.dueDate,
          ),
          isFalse,
        );

        final rows = await db.transactionsDao.getTransactions();
        expect(rows, hasLength(1));
        expect(rows.single.dueDate, DateTime(2026, 9, 30));
        expect(rows.single.occurredAt, DateTime(2026, 9, 30));
        expect(rows.single.recurringRuleId, pendings.first.rule.id);

        final after = await engine.pendingConfirmations(now: now);
        expect(after.map((p) => p.dueDate), [DateTime(2026, 10)]);
      },
    );

    test('confirming a newer pending keeps older pendings listed', () async {
      await askFirstRule(startDate: DateTime(2026, 9, 29));
      final now = DateTime(2026, 10, 1, 9);
      final pendings = await engine.pendingConfirmations(now: now);
      expect(pendings, hasLength(3));

      // Confirm the newest first: older pendings must not be lost.
      await engine.postOccurrence(
        rule: pendings.last.rule,
        dueDate: pendings.last.dueDate,
      );

      final after = await engine.pendingConfirmations(now: now);
      expect(after.map((p) => p.dueDate), [
        DateTime(2026, 9, 29),
        DateTime(2026, 9, 30),
      ]);
    });

    test('dismiss skips the occurrence permanently', () async {
      final ruleId = await askFirstRule(startDate: DateTime(2026, 9, 30));
      final now = DateTime(2026, 10, 1, 9);

      await engine.skipOccurrence(
        ruleId: ruleId,
        dueDate: DateTime(2026, 9, 30),
      );
      // Dismissing twice is a no-op.
      await engine.skipOccurrence(
        ruleId: ruleId,
        dueDate: DateTime(2026, 9, 30),
      );

      var pendings = await engine.pendingConfirmations(now: now);
      expect(pendings.map((p) => p.dueDate), [DateTime(2026, 10)]);
      // An engine re-run does not resurface the dismissed occurrence.
      await engine.runCatchUp(now: now);
      pendings = await engine.pendingConfirmations(now: now);
      expect(pendings.map((p) => p.dueDate), [DateTime(2026, 10)]);
      expect(await db.transactionsDao.getTransactions(), isEmpty);
    });

    test('auto-post respects previously dismissed dates', () async {
      final ruleId = await askFirstRule(startDate: DateTime(2026, 9, 29));
      final now = DateTime(2026, 10, 1, 9);
      await engine.skipOccurrence(
        ruleId: ruleId,
        dueDate: DateTime(2026, 9, 30),
      );

      // Switch the rule to auto-post: the dismissed date stays skipped.
      final rule = await db.recurringRulesDao.getRule(ruleId);
      await service.updateRule(
        ruleId,
        ruleDraft(
          accountId: accountId,
          categoryId: categoryId,
          frequency: rule!.frequency,
          startDate: rule.startDate,
        ),
      );
      final run = await engine.runCatchUp(now: now);
      expect(run.postedCount, 2);
      expect(
        (await db.transactionsDao.getTransactions()).map((t) => t.dueDate),
        [DateTime(2026, 9, 29), DateTime(2026, 10)],
      );
    });

    test('disabled ask-first rules surface no pendings', () async {
      await service.createRule(
        ruleDraft(
          accountId: accountId,
          categoryId: categoryId,
          startDate: DateTime(2026, 9, 29),
          mode: RecurringMode.askFirst,
          isActive: false,
        ),
      );
      expect(
        await engine.pendingConfirmations(now: DateTime(2026, 10)),
        isEmpty,
      );
    });
  });

  test(
    'dateOnly is applied to occurrence dates with time components',
    () async {
      await service.createRule(
        ruleDraft(
          accountId: accountId,
          categoryId: categoryId,
          startDate: DateTime(2026, 9, 30, 18, 45),
        ),
      );
      await engine.runCatchUp(now: DateTime(2026, 10, 1, 9));

      final rows = await db.transactionsDao.getTransactions();
      expect(rows.map((t) => t.dueDate), [
        DateTime(2026, 9, 30),
        DateTime(2026, 10),
      ]);
      // dateOnly() on an already-clean date is the identity.
      expect(dateOnly(DateTime(2026, 10)), DateTime(2026, 10));
    },
  );
}
