import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/money/money.dart';
import 'package:budgetwise/features/accounts/domain/account_balance.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime(2026, 9, 30);

Account _account({
  String id = 'acc-1',
  int openingBalanceMinor = 0,
  String currencyCode = 'PHP',
}) {
  return Account(
    id: id,
    name: 'Test',
    type: AccountType.cash,
    currencyCode: currencyCode,
    openingBalanceMinor: openingBalanceMinor,
    openingDate: _now,
    isArchived: false,
    sortOrder: 0,
    createdAt: _now,
    updatedAt: _now,
  );
}

int _nextId = 0;

Transaction _transaction({
  required TransactionType type,
  required int amountMinor,
  String currencyCode = 'PHP',
  String accountId = 'acc-1',
  String? toAccountId,
  String? exchangeRate,
  int? transferFeeMinor,
  DateTime? deletedAt,
}) {
  _nextId += 1;
  return Transaction(
    id: 'tx-$_nextId',
    type: type,
    amountMinor: amountMinor,
    currencyCode: currencyCode,
    accountId: accountId,
    toAccountId: toAccountId,
    occurredAt: _now,
    exchangeRate: exchangeRate,
    transferFeeMinor: transferFeeMinor,
    deletedAt: deletedAt,
    createdAt: _now,
    updatedAt: _now,
  );
}

void main() {
  group('AccountBalance.of', () {
    test('returns the opening balance with no transactions', () {
      final balance = AccountBalance.of(
        _account(openingBalanceMinor: 15000),
        const [],
      );
      expect(balance, const Money(minorUnits: 15000, currencyCode: 'PHP'));
    });

    test('income adds, expense subtracts', () {
      final balance = AccountBalance.of(_account(), [
        _transaction(type: TransactionType.income, amountMinor: 50000),
        _transaction(type: TransactionType.expense, amountMinor: 12500),
      ]);
      expect(balance, const Money(minorUnits: 37500, currencyCode: 'PHP'));
    });

    test('same-currency transfer debits source and credits destination', () {
      final transfer = _transaction(
        type: TransactionType.transfer,
        amountMinor: 10000,
        toAccountId: 'acc-2',
      );
      final source = AccountBalance.of(_account(openingBalanceMinor: 20000), [
        transfer,
      ]);
      final dest = AccountBalance.of(_account(id: 'acc-2'), [transfer]);
      expect(source, const Money(minorUnits: 10000, currencyCode: 'PHP'));
      expect(dest, const Money(minorUnits: 10000, currencyCode: 'PHP'));
    });

    test('transfer fee is debited from the source only', () {
      final transfer = _transaction(
        type: TransactionType.transfer,
        amountMinor: 10000,
        toAccountId: 'acc-2',
        transferFeeMinor: 250,
      );
      final source = AccountBalance.of(_account(openingBalanceMinor: 20000), [
        transfer,
      ]);
      final dest = AccountBalance.of(_account(id: 'acc-2'), [transfer]);
      expect(source, const Money(minorUnits: 9750, currencyCode: 'PHP'));
      expect(dest, const Money(minorUnits: 10000, currencyCode: 'PHP'));
    });

    test('cross-currency transfer converts the incoming leg', () {
      // USD 100.00 -> PHP at 58.50 per USD: 10000 * 0.585 = 5850 centavos.
      final transfer = _transaction(
        type: TransactionType.transfer,
        amountMinor: 10000,
        currencyCode: 'USD',
        accountId: 'usd-acc',
        toAccountId: 'php-acc',
        exchangeRate: '0.585',
      );
      final source = AccountBalance.of(
        _account(id: 'usd-acc', currencyCode: 'USD'),
        [transfer],
      );
      final dest = AccountBalance.of(_account(id: 'php-acc'), [transfer]);
      expect(source, const Money(minorUnits: -10000, currencyCode: 'USD'));
      expect(dest, const Money(minorUnits: 5850, currencyCode: 'PHP'));
    });

    test('same-currency transfer ignores a missing exchange rate', () {
      final transfer = _transaction(
        type: TransactionType.transfer,
        amountMinor: 10000,
        toAccountId: 'acc-2',
      );
      final dest = AccountBalance.of(_account(id: 'acc-2'), [transfer]);
      expect(dest, const Money(minorUnits: 10000, currencyCode: 'PHP'));
    });

    test('cross-currency transfer without a rate throws', () {
      final transfer = _transaction(
        type: TransactionType.transfer,
        amountMinor: 10000,
        currencyCode: 'USD',
        accountId: 'usd-acc',
        toAccountId: 'php-acc',
      );
      expect(
        () => AccountBalance.of(_account(id: 'php-acc'), [transfer]),
        throwsArgumentError,
      );
    });

    test('soft-deleted transactions are excluded', () {
      final balance = AccountBalance.of(_account(), [
        _transaction(type: TransactionType.income, amountMinor: 50000),
        _transaction(
          type: TransactionType.expense,
          amountMinor: 50000,
          deletedAt: _now,
        ),
      ]);
      expect(balance, const Money(minorUnits: 50000, currencyCode: 'PHP'));
    });

    test('transactions of other accounts are ignored', () {
      final balance = AccountBalance.of(_account(), [
        _transaction(
          type: TransactionType.income,
          amountMinor: 99999,
          accountId: 'acc-9',
        ),
      ]);
      expect(balance, const Money(minorUnits: 0, currencyCode: 'PHP'));
    });

    test('currency mismatch on a plain leg throws', () {
      final tx = _transaction(
        type: TransactionType.expense,
        amountMinor: 100,
        currencyCode: 'USD',
      );
      expect(() => AccountBalance.of(_account(), [tx]), throwsArgumentError);
    });
  });

  group('AccountBalance.convertMinorUnits', () {
    test('exact conversions', () {
      expect(AccountBalance.convertMinorUnits(10000, '0.585'), 5850);
      expect(AccountBalance.convertMinorUnits(10000, '1'), 10000);
      expect(AccountBalance.convertMinorUnits(10000, '58.50'), 585000);
    });

    test('rounds half-up', () {
      // 100 * 0.333 = 33.3 -> 33; 100 * 0.335 = 33.5 -> 34.
      expect(AccountBalance.convertMinorUnits(100, '0.333'), 33);
      expect(AccountBalance.convertMinorUnits(100, '0.335'), 34);
    });

    test('rejects malformed rates', () {
      expect(
        () => AccountBalance.convertMinorUnits(100, 'abc'),
        throwsFormatException,
      );
      expect(
        () => AccountBalance.convertMinorUnits(100, '1.2.3'),
        throwsFormatException,
      );
      expect(
        () => AccountBalance.convertMinorUnits(100, '-0.5'),
        throwsFormatException,
      );
      expect(
        () => AccountBalance.convertMinorUnits(100, ''),
        throwsFormatException,
      );
    });
  });
}
