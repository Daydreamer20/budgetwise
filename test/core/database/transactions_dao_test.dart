import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:flutter_test/flutter_test.dart';

import 'test_database.dart';

Future<String> _createAccount(AppDatabase db, String name) {
  return db.accountsDao.createAccount(
    name: name,
    type: AccountType.cash,
    currencyCode: 'PHP',
  );
}

Future<String> _createTransaction(
  AppDatabase db, {
  required String accountId,
  required TransactionType type,
  required int amountMinor,
  required DateTime occurredAt,
  String? categoryId,
  String? payee,
}) {
  return db.transactionsDao.createTransaction(
    type: type,
    amountMinor: amountMinor,
    currencyCode: 'PHP',
    accountId: accountId,
    occurredAt: occurredAt,
    categoryId: categoryId,
    payee: payee,
  );
}

void main() {
  group('TransactionsDao', () {
    test('insert emits on watchTransactions', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      final accountId = await _createAccount(db, 'Cash');

      final expectation = expectLater(
        db.transactionsDao.watchTransactions(),
        // emitsThrough: drift may coalesce the initial empty emission
        // with the insert when they happen back-to-back.
        emitsThrough(
          predicate<List<Transaction>>(
            (transactions) =>
                transactions.length == 1 &&
                transactions.single.payee == 'Jollibee',
          ),
        ),
      );

      await _createTransaction(
        db,
        accountId: accountId,
        type: TransactionType.expense,
        amountMinor: 25000,
        occurredAt: DateTime(2026, 9, 15),
        payee: 'Jollibee',
      );

      await expectation;
    });

    test('orders by occurredAt descending', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      final accountId = await _createAccount(db, 'Cash');
      await _createTransaction(
        db,
        accountId: accountId,
        type: TransactionType.expense,
        amountMinor: 10000,
        occurredAt: DateTime(2026, 9),
        payee: 'first',
      );
      await _createTransaction(
        db,
        accountId: accountId,
        type: TransactionType.expense,
        amountMinor: 20000,
        occurredAt: DateTime(2026, 9, 20),
        payee: 'second',
      );
      await _createTransaction(
        db,
        accountId: accountId,
        type: TransactionType.expense,
        amountMinor: 30000,
        occurredAt: DateTime(2026, 9, 10),
        payee: 'third',
      );

      final transactions = await db.transactionsDao.watchTransactions().first;
      expect(transactions.map((t) => t.payee), ['second', 'third', 'first']);
    });

    test('filters by account, category, type, and date range', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      final cashId = await _createAccount(db, 'Cash');
      final bankId = await _createAccount(db, 'Bank');
      final foodId = await db.categoriesDao.createCategory(
        name: 'Food',
        kind: CategoryKind.expense,
      );

      await _createTransaction(
        db,
        accountId: cashId,
        type: TransactionType.expense,
        amountMinor: 10000,
        occurredAt: DateTime(2026, 9, 5),
        categoryId: foodId,
        payee: 'cash-food-sep',
      );
      await _createTransaction(
        db,
        accountId: bankId,
        type: TransactionType.expense,
        amountMinor: 20000,
        occurredAt: DateTime(2026, 9, 6),
        categoryId: foodId,
        payee: 'bank-food-sep',
      );
      await _createTransaction(
        db,
        accountId: cashId,
        type: TransactionType.income,
        amountMinor: 50000,
        occurredAt: DateTime(2026, 9, 7),
        payee: 'cash-income-sep',
      );
      await _createTransaction(
        db,
        accountId: cashId,
        type: TransactionType.expense,
        amountMinor: 30000,
        occurredAt: DateTime(2026, 10, 2),
        categoryId: foodId,
        payee: 'cash-food-oct',
      );

      Future<List<String>> payees({
        String? accountId,
        String? categoryId,
        TransactionType? type,
        DateTime? from,
        DateTime? to,
      }) async {
        final rows = await db.transactionsDao
            .watchTransactions(
              accountId: accountId,
              categoryId: categoryId,
              type: type,
              from: from,
              to: to,
            )
            .first;
        return rows.map((t) => t.payee!).toList();
      }

      expect(await payees(accountId: cashId), [
        'cash-food-oct',
        'cash-income-sep',
        'cash-food-sep',
      ]);
      expect(await payees(categoryId: foodId), [
        'cash-food-oct',
        'bank-food-sep',
        'cash-food-sep',
      ]);
      expect(await payees(type: TransactionType.income), ['cash-income-sep']);
      expect(await payees(from: DateTime(2026, 9), to: DateTime(2026, 10)), [
        'cash-income-sep',
        'bank-food-sep',
        'cash-food-sep',
      ]);
      expect(
        await payees(
          accountId: cashId,
          type: TransactionType.expense,
          from: DateTime(2026, 9),
          to: DateTime(2026, 10),
        ),
        ['cash-food-sep'],
      );
    });

    test('update is reflected in the stream', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      final accountId = await _createAccount(db, 'Cash');
      final id = await _createTransaction(
        db,
        accountId: accountId,
        type: TransactionType.expense,
        amountMinor: 25000,
        occurredAt: DateTime(2026, 9, 15),
        payee: 'Jollibee',
      );

      final expectation = expectLater(
        db.transactionsDao.watchTransactions(),
        emitsThrough(
          predicate<List<Transaction>>(
            (transactions) => transactions.single.amountMinor == 30000,
          ),
        ),
      );

      await db.transactionsDao.updateTransaction(
        id,
        const TransactionsCompanion(amountMinor: Value(30000)),
      );

      await expectation;
    });

    test('soft delete hides the row unless requested', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      final accountId = await _createAccount(db, 'Cash');
      final id = await _createTransaction(
        db,
        accountId: accountId,
        type: TransactionType.expense,
        amountMinor: 25000,
        occurredAt: DateTime(2026, 9, 15),
        payee: 'Jollibee',
      );

      await db.transactionsDao.softDeleteTransaction(id);

      expect(await db.transactionsDao.watchTransactions().first, isEmpty);
      final withDeleted = await db.transactionsDao
          .watchTransactions(includeDeleted: true)
          .first;
      expect(withDeleted.single.deletedAt, isNotNull);

      await db.transactionsDao.restoreTransaction(id);
      expect(
        (await db.transactionsDao.watchTransactions().first).single.payee,
        'Jollibee',
      );
    });

    test('transfer links two accounts', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      final cashId = await _createAccount(db, 'Cash');
      final bankId = await _createAccount(db, 'Bank');

      final id = await db.transactionsDao.createTransaction(
        type: TransactionType.transfer,
        amountMinor: 100000,
        currencyCode: 'PHP',
        accountId: cashId,
        toAccountId: bankId,
        occurredAt: DateTime(2026, 9, 15),
      );

      final transfer = await db.transactionsDao.watchTransactionById(id).first;
      expect(transfer?.type, TransactionType.transfer);
      expect(transfer?.accountId, cashId);
      expect(transfer?.toAccountId, bankId);
      expect(transfer?.amountMinor, 100000);
    });

    test('watchTransactionsForAccount sees both transfer legs', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      final cashId = await _createAccount(db, 'Cash');
      final bankId = await _createAccount(db, 'Bank');
      final otherId = await _createAccount(db, 'Other');

      await _createTransaction(
        db,
        accountId: cashId,
        type: TransactionType.expense,
        amountMinor: 1000,
        occurredAt: DateTime(2026, 9, 10),
      );
      await db.transactionsDao.createTransaction(
        type: TransactionType.transfer,
        amountMinor: 5000,
        currencyCode: 'PHP',
        accountId: cashId,
        toAccountId: bankId,
        occurredAt: DateTime(2026, 9, 12),
      );
      await _createTransaction(
        db,
        accountId: otherId,
        type: TransactionType.income,
        amountMinor: 777,
        occurredAt: DateTime(2026, 9, 14),
      );

      final cashLegs = await db.transactionsDao
          .watchTransactionsForAccount(cashId)
          .first;
      expect(cashLegs, hasLength(2));

      final bankLegs = await db.transactionsDao
          .watchTransactionsForAccount(bankId)
          .first;
      expect(bankLegs, hasLength(1));
      expect(bankLegs.single.type, TransactionType.transfer);

      final otherLegs = await db.transactionsDao
          .watchTransactionsForAccount(otherId)
          .first;
      expect(otherLegs, hasLength(1));
    });
  });
}
