import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/accounts/domain/account_balance.dart';
import 'package:budgetwise/features/reports/domain/net_worth_series.dart';
import 'package:flutter_test/flutter_test.dart';

final _period = DatePeriod(start: DateTime(2026, 9), end: DateTime(2026, 9, 5));

Account _account({
  String id = 'acc-1',
  int openingBalanceMinor = 0,
  String currencyCode = 'PHP',
  DateTime? openingDate,
}) {
  final opened = openingDate ?? DateTime(2026);
  return Account(
    id: id,
    name: 'Test $id',
    type: AccountType.cash,
    currencyCode: currencyCode,
    openingBalanceMinor: openingBalanceMinor,
    openingDate: opened,
    isArchived: false,
    sortOrder: 0,
    createdAt: opened,
    updatedAt: opened,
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
  DateTime? occurredAt,
  DateTime? deletedAt,
}) {
  _nextId += 1;
  final at = occurredAt ?? DateTime(2026);
  return Transaction(
    id: 'tx-$_nextId',
    type: type,
    amountMinor: amountMinor,
    currencyCode: currencyCode,
    accountId: accountId,
    toAccountId: toAccountId,
    occurredAt: at,
    exchangeRate: exchangeRate,
    transferFeeMinor: transferFeeMinor,
    deletedAt: deletedAt,
    createdAt: at,
    updatedAt: at,
  );
}

List<CurrencyNetWorthSeries> _reconstruct({
  List<Account> accounts = const [],
  List<Transaction> transactions = const [],
}) => NetWorthSeries.reconstruct(
  accounts: accounts,
  transactions: transactions,
  period: _period,
);

List<int> _values(List<CurrencyNetWorthSeries> series, String currency) =>
    series
        .firstWhere((s) => s.currencyCode == currency)
        .points
        .map((p) => p.netWorthMinor)
        .toList();

void main() {
  group('NetWorthSeries.reconstruct', () {
    test('returns no series when there are no accounts', () {
      expect(_reconstruct(), isEmpty);
    });

    test('account with no transactions holds its opening balance', () {
      final series = _reconstruct(
        accounts: [_account(openingBalanceMinor: 15000)],
      );
      expect(series, hasLength(1));
      expect(series.single.currencyCode, 'PHP');
      expect(series.single.points, hasLength(5));
      expect(_values(series, 'PHP'), [15000, 15000, 15000, 15000, 15000]);
      expect(series.single.points.map((p) => p.date), [
        DateTime(2026, 9),
        DateTime(2026, 9, 2),
        DateTime(2026, 9, 3),
        DateTime(2026, 9, 4),
        DateTime(2026, 9, 5),
      ]);
    });

    test('account opened mid-period contributes zero before opening', () {
      final series = _reconstruct(
        accounts: [
          _account(
            openingBalanceMinor: 10000,
            openingDate: DateTime(2026, 9, 3),
          ),
        ],
      );
      expect(_values(series, 'PHP'), [0, 0, 10000, 10000, 10000]);
    });

    test('income and expense move the series as step changes', () {
      final series = _reconstruct(
        accounts: [_account(openingBalanceMinor: 10000)],
        transactions: [
          _transaction(
            type: TransactionType.income,
            amountMinor: 5000,
            occurredAt: DateTime(2026, 9, 2, 10),
          ),
          _transaction(
            type: TransactionType.expense,
            amountMinor: 2000,
            occurredAt: DateTime(2026, 9, 4, 18, 30),
          ),
        ],
      );
      // Time-of-day is ignored: the whole day's balance reflects the leg.
      expect(_values(series, 'PHP'), [10000, 15000, 15000, 13000, 13000]);
    });

    test('transactions before the period fold into the starting balance', () {
      final series = _reconstruct(
        accounts: [_account(openingBalanceMinor: 10000)],
        transactions: [
          _transaction(
            type: TransactionType.income,
            amountMinor: 7000,
            occurredAt: DateTime(2026, 8, 15),
          ),
          _transaction(
            type: TransactionType.expense,
            amountMinor: 1000,
            occurredAt: DateTime(2026, 9, 3),
          ),
        ],
      );
      expect(_values(series, 'PHP'), [17000, 17000, 16000, 16000, 16000]);
    });

    test('transactions after the period are ignored', () {
      final series = _reconstruct(
        accounts: [_account(openingBalanceMinor: 10000)],
        transactions: [
          _transaction(
            type: TransactionType.income,
            amountMinor: 99999,
            occurredAt: DateTime(2026, 9, 6),
          ),
        ],
      );
      expect(_values(series, 'PHP'), [10000, 10000, 10000, 10000, 10000]);
    });

    test('soft-deleted transactions are excluded', () {
      final series = _reconstruct(
        accounts: [_account(openingBalanceMinor: 10000)],
        transactions: [
          _transaction(
            type: TransactionType.income,
            amountMinor: 5000,
            occurredAt: DateTime(2026, 9, 2),
            deletedAt: DateTime(2026, 9, 3),
          ),
        ],
      );
      expect(_values(series, 'PHP'), [10000, 10000, 10000, 10000, 10000]);
    });

    test('multi-currency accounts produce one series per currency', () {
      final series = _reconstruct(
        accounts: [
          _account(id: 'php', openingBalanceMinor: 10000),
          _account(id: 'usd', openingBalanceMinor: 20000, currencyCode: 'USD'),
        ],
        transactions: [
          _transaction(
            type: TransactionType.expense,
            amountMinor: 1000,
            accountId: 'php',
            occurredAt: DateTime(2026, 9, 2),
          ),
          _transaction(
            type: TransactionType.expense,
            amountMinor: 2500,
            currencyCode: 'USD',
            accountId: 'usd',
            occurredAt: DateTime(2026, 9, 2),
          ),
        ],
      );
      expect(series.map((s) => s.currencyCode), ['PHP', 'USD']);
      // Currencies are never mixed: each series moves on its own legs.
      expect(_values(series, 'PHP'), [10000, 9000, 9000, 9000, 9000]);
      expect(_values(series, 'USD'), [20000, 17500, 17500, 17500, 17500]);
    });

    test('same-currency transfer keeps total net worth flat', () {
      final transfer = _transaction(
        type: TransactionType.transfer,
        amountMinor: 4000,
        accountId: 'a',
        toAccountId: 'b',
        occurredAt: DateTime(2026, 9, 2),
      );
      final series = _reconstruct(
        accounts: [
          _account(id: 'a', openingBalanceMinor: 10000),
          _account(id: 'b', openingBalanceMinor: 5000),
        ],
        transactions: [transfer],
      );
      // Source drops, destination rises: the per-currency total is flat.
      expect(_values(series, 'PHP'), [15000, 15000, 15000, 15000, 15000]);
    });

    test('transfer fee reduces net worth (source leg only)', () {
      final series = _reconstruct(
        accounts: [
          _account(id: 'a', openingBalanceMinor: 10000),
          _account(id: 'b', openingBalanceMinor: 5000),
        ],
        transactions: [
          _transaction(
            type: TransactionType.transfer,
            amountMinor: 4000,
            accountId: 'a',
            toAccountId: 'b',
            transferFeeMinor: 100,
            occurredAt: DateTime(2026, 9, 2),
          ),
        ],
      );
      expect(_values(series, 'PHP'), [15000, 14900, 14900, 14900, 14900]);
    });

    test('cross-currency transfer converts the destination leg', () {
      final series = _reconstruct(
        accounts: [
          _account(id: 'usd', openingBalanceMinor: 10000, currencyCode: 'USD'),
          _account(id: 'php'),
        ],
        transactions: [
          // USD 100.00 -> PHP at 58.50: 10000 * 0.585 = 585000 centavos.
          _transaction(
            type: TransactionType.transfer,
            amountMinor: 10000,
            currencyCode: 'USD',
            accountId: 'usd',
            toAccountId: 'php',
            exchangeRate: '58.50',
            occurredAt: DateTime(2026, 9, 2),
          ),
        ],
      );
      expect(_values(series, 'USD'), [10000, 0, 0, 0, 0]);
      expect(_values(series, 'PHP'), [0, 585000, 585000, 585000, 585000]);
    });

    test('incoming transfer leg is found via toAccountId', () {
      // Only the destination account is in scope: its series still rises.
      final series = _reconstruct(
        accounts: [_account(id: 'b', openingBalanceMinor: 5000)],
        transactions: [
          _transaction(
            type: TransactionType.transfer,
            amountMinor: 4000,
            accountId: 'a',
            toAccountId: 'b',
            occurredAt: DateTime(2026, 9, 3),
          ),
        ],
      );
      expect(_values(series, 'PHP'), [5000, 5000, 9000, 9000, 9000]);
    });

    test('last point converges to AccountBalance.of over all rows', () {
      final accounts = [
        _account(id: 'a', openingBalanceMinor: 10000),
        _account(id: 'b', openingBalanceMinor: 5000),
      ];
      final transactions = [
        _transaction(
          type: TransactionType.income,
          amountMinor: 3000,
          accountId: 'a',
          occurredAt: DateTime(2026, 9),
        ),
        _transaction(
          type: TransactionType.transfer,
          amountMinor: 2000,
          accountId: 'a',
          toAccountId: 'b',
          transferFeeMinor: 50,
          occurredAt: DateTime(2026, 9, 4),
        ),
      ];
      final series = _reconstruct(
        accounts: accounts,
        transactions: transactions,
      );
      final expected =
          AccountBalance.of(accounts[0], transactions).minorUnits +
          AccountBalance.of(accounts[1], transactions).minorUnits;
      expect(_values(series, 'PHP').last, expected);
    });

    test(
      'currency mismatch on an expense leg throws (parity with balance)',
      () {
        expect(
          () => _reconstruct(
            accounts: [_account()],
            transactions: [
              _transaction(
                type: TransactionType.expense,
                amountMinor: 100,
                currencyCode: 'USD',
                occurredAt: DateTime(2026, 9, 2),
              ),
            ],
          ),
          throwsArgumentError,
        );
      },
    );
  });
}
