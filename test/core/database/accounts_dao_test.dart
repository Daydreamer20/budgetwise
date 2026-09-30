import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:flutter_test/flutter_test.dart';

import 'test_database.dart';

Future<String> _createAccount(
  AppDatabase db, {
  required String name,
  AccountType type = AccountType.cash,
  int sortOrder = 0,
}) {
  return db.accountsDao.createAccount(
    name: name,
    type: type,
    currencyCode: 'PHP',
    sortOrder: sortOrder,
  );
}

void main() {
  group('AccountsDao', () {
    test('insert emits on watchAccounts', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      final expectation = expectLater(
        db.accountsDao.watchAccounts(),
        // emitsThrough: drift may coalesce the initial empty emission
        // with the insert when they happen back-to-back.
        emitsThrough(
          predicate<List<Account>>(
            (accounts) =>
                accounts.length == 1 && accounts.single.name == 'Cash',
          ),
        ),
      );

      await _createAccount(db, name: 'Cash');

      await expectation;
    });

    test('update is reflected in the stream', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      final id = await _createAccount(db, name: 'Cash');

      final expectation = expectLater(
        db.accountsDao.watchAccounts(),
        emitsThrough(
          predicate<List<Account>>(
            (accounts) => accounts.single.name == 'Petty cash',
          ),
        ),
      );

      await db.accountsDao.updateAccount(
        id,
        const AccountsCompanion(name: Value('Petty cash')),
      );

      await expectation;
    });

    test('archived accounts are hidden unless requested', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      final id = await _createAccount(db, name: 'Cash');
      await db.accountsDao.setAccountArchived(id, archived: true);

      expect(await db.accountsDao.watchAccounts().first, isEmpty);
      expect(
        await db.accountsDao.watchAccounts(includeArchived: true).first,
        predicate<List<Account>>((accounts) => accounts.single.isArchived),
      );

      await db.accountsDao.setAccountArchived(id, archived: false);
      expect((await db.accountsDao.watchAccounts().first).single.name, 'Cash');
    });

    test('orders by sortOrder then name', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      await _createAccount(
        db,
        name: 'Bank',
        type: AccountType.bank,
        sortOrder: 2,
      );
      await _createAccount(
        db,
        name: 'Wallet',
        type: AccountType.ewallet,
        sortOrder: 1,
      );
      await _createAccount(db, name: 'Cash', sortOrder: 1);

      final accounts = await db.accountsDao.watchAccounts().first;
      expect(accounts.map((a) => a.name), ['Cash', 'Wallet', 'Bank']);
    });

    test('reorderAccounts rewrites sortOrder atomically', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      final a = await _createAccount(db, name: 'A');
      final b = await _createAccount(db, name: 'B');
      final c = await _createAccount(db, name: 'C');

      await db.accountsDao.reorderAccounts([c, a, b]);

      final accounts = await db.accountsDao.watchAccounts().first;
      expect(accounts.map((account) => account.id), [c, a, b]);
      expect(accounts.map((account) => account.sortOrder), [0, 1, 2]);
    });

    test('watchAccountById emits the account or null', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      final id = await _createAccount(db, name: 'Cash');

      await expectLater(
        db.accountsDao.watchAccountById(id),
        emits(predicate<Account?>((account) => account?.name == 'Cash')),
      );
      await expectLater(
        db.accountsDao.watchAccountById('missing'),
        emits(isNull),
      );
    });

    test('delete removes the account from the stream', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      final id = await _createAccount(db, name: 'Cash');

      final expectation = expectLater(
        db.accountsDao.watchAccounts(),
        emitsThrough(isEmpty),
      );

      await db.accountsDao.deleteAccount(id);

      await expectation;
    });
  });
}
