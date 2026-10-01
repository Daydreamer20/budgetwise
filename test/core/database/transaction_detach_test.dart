import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import 'test_database.dart';

/// Linked-transaction detach behavior (PLAN.md G4 acceptance): when a
/// linked transaction is edited in a money-relevant way or deleted, the
/// goal contribution survives as a manual entry with its link cleared.
void main() {
  late AppDatabase db;
  late String accountId;
  late String goalId;
  late String txId;
  late String contributionId;

  setUp(() async {
    db = openTestDatabase();
    accountId = await db.accountsDao.createAccount(
      name: 'Cash',
      type: AccountType.cash,
      currencyCode: 'PHP',
    );
    goalId = await db.goalsDao.createGoal(
      name: 'Emergency fund',
      targetAmountMinor: 100000,
      currencyCode: 'PHP',
    );
    txId = await db.transactionsDao.createTransaction(
      type: TransactionType.expense,
      amountMinor: 5000,
      currencyCode: 'PHP',
      accountId: accountId,
      occurredAt: DateTime(2026, 10, 5),
    );
    contributionId = await db.goalsDao.addContribution(
      goalId: goalId,
      amountMinor: 5000,
      date: DateTime(2026, 10, 5),
      linkedTransactionId: txId,
    );
  });

  tearDown(() async {
    await db.close();
  });

  Future<GoalContribution> contribution() async =>
      (await db.goalsDao.getContribution(contributionId))!;

  group('transaction link detach', () {
    test('editing the amount detaches the link', () async {
      await db.transactionsDao.updateTransaction(
        txId,
        const TransactionsCompanion(amountMinor: Value(6000)),
      );

      final updated = await contribution();
      expect(updated.linkedTransactionId, isNull);
      // The entry itself survives as a manual row.
      expect(updated.amountMinor, 5000);
    });

    test('editing the currency detaches the link', () async {
      await db.transactionsDao.updateTransaction(
        txId,
        const TransactionsCompanion(currencyCode: Value('USD')),
      );

      expect((await contribution()).linkedTransactionId, isNull);
    });

    test('editing the type detaches the link', () async {
      await db.transactionsDao.updateTransaction(
        txId,
        const TransactionsCompanion(type: Value(TransactionType.income)),
      );

      expect((await contribution()).linkedTransactionId, isNull);
    });

    test('editing the account detaches the link', () async {
      final otherAccount = await db.accountsDao.createAccount(
        name: 'Bank',
        type: AccountType.bank,
        currencyCode: 'PHP',
      );
      await db.transactionsDao.updateTransaction(
        txId,
        TransactionsCompanion(accountId: Value(otherAccount)),
      );

      expect((await contribution()).linkedTransactionId, isNull);
    });

    test('a note-only edit keeps the link', () async {
      await db.transactionsDao.updateTransaction(
        txId,
        const TransactionsCompanion(note: Value('groceries')),
      );

      expect((await contribution()).linkedTransactionId, txId);
    });

    test('a payee-only edit keeps the link', () async {
      await db.transactionsDao.updateTransaction(
        txId,
        const TransactionsCompanion(payee: Value('Store')),
      );

      expect((await contribution()).linkedTransactionId, txId);
    });

    test('soft-delete detaches the link', () async {
      await db.transactionsDao.softDeleteTransaction(txId);

      final updated = await contribution();
      expect(updated.linkedTransactionId, isNull);
      expect(updated.amountMinor, 5000);
    });

    test('hard delete detaches the link', () async {
      await db.transactionsDao.deleteTransaction(txId);

      final updated = await contribution();
      expect(updated.linkedTransactionId, isNull);
      expect(updated.amountMinor, 5000);
    });
  });
}
