import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/accounts/domain/account_balance.dart';
import 'package:budgetwise/features/import_export/domain/account_statement.dart';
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
  String? categoryId,
  String? payee,
  String? note,
}) {
  _nextId += 1;
  final at = occurredAt ?? DateTime(2026, 9, 2);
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
    categoryId: categoryId,
    payee: payee,
    note: note,
    deletedAt: deletedAt,
    createdAt: at,
    updatedAt: at,
  );
}

AccountStatementData _build({
  required Account account,
  required List<Transaction> transactions,
}) => buildAccountStatement(
  account: account,
  transactions: transactions,
  period: _period,
);

void main() {
  group('buildAccountStatement', () {
    test('running balances accumulate over in-period rows in order', () {
      final account = _account(openingBalanceMinor: 10000);
      final data = _build(
        account: account,
        transactions: [
          _transaction(
            type: TransactionType.expense,
            amountMinor: 2500,
            occurredAt: DateTime(2026, 9, 2),
            payee: 'Grocery',
            note: 'weekly shop',
          ),
          _transaction(
            type: TransactionType.income,
            amountMinor: 9000,
            occurredAt: DateTime(2026, 9),
          ),
        ],
      );

      expect(data.accountName, 'Test acc-1');
      expect(data.currencyCode, 'PHP');
      expect(data.openingBalanceMinor, 10000);
      expect(data.lines, hasLength(2));
      // Ascending by date regardless of input order.
      expect(data.lines[0].date, DateTime(2026, 9));
      expect(data.lines[0].amountMinor, 9000);
      expect(data.lines[0].balanceMinor, 19000);
      expect(data.lines[1].date, DateTime(2026, 9, 2));
      expect(data.lines[1].amountMinor, -2500);
      expect(data.lines[1].balanceMinor, 16500);
      expect(data.closingBalanceMinor, 16500);
      // Description fields pass through untouched.
      expect(data.lines[1].payee, 'Grocery');
      expect(data.lines[1].note, 'weekly shop');
    });

    test('pre-period rows fold into the opening balance', () {
      final account = _account(openingBalanceMinor: 5000);
      final data = _build(
        account: account,
        transactions: [
          _transaction(
            type: TransactionType.income,
            amountMinor: 2000,
            occurredAt: DateTime(2026, 8, 15),
          ),
          _transaction(
            type: TransactionType.expense,
            amountMinor: 700,
            occurredAt: DateTime(2026, 9, 3),
          ),
        ],
      );

      expect(data.lines, hasLength(1));
      expect(data.openingBalanceMinor, 7000);
      expect(data.lines[0].balanceMinor, 6300);
      expect(data.closingBalanceMinor, 6300);
    });

    test('same-currency transfer out subtracts amount plus fee', () {
      final account = _account(openingBalanceMinor: 10000);
      final data = _build(
        account: account,
        transactions: [
          _transaction(
            type: TransactionType.transfer,
            amountMinor: 4000,

            toAccountId: 'acc-2',
            transferFeeMinor: 100,
            occurredAt: DateTime(2026, 9, 2),
          ),
        ],
      );

      expect(data.lines, hasLength(1));
      expect(data.lines[0].type, TransactionType.transfer);
      expect(data.lines[0].amountMinor, -4100);
      expect(data.lines[0].balanceMinor, 5900);
      expect(data.closingBalanceMinor, 5900);
    });

    test('same-currency transfer in adds the amount without the fee', () {
      final account = _account(id: 'acc-2');
      final data = _build(
        account: account,
        transactions: [
          _transaction(
            type: TransactionType.transfer,
            amountMinor: 4000,

            toAccountId: 'acc-2',
            transferFeeMinor: 100,
            occurredAt: DateTime(2026, 9, 2),
          ),
        ],
      );

      expect(data.lines, hasLength(1));
      expect(data.lines[0].amountMinor, 4000);
      expect(data.closingBalanceMinor, 4000);
    });

    test('cross-currency transfer in converts with the exchange rate', () {
      // acc-1 is a USD account; the statement account acc-2 is PHP and
      // receives 4000 USD at 56.25 PHP/USD.
      final account = _account(id: 'acc-2');
      final data = _build(
        account: account,
        transactions: [
          _transaction(
            type: TransactionType.transfer,
            amountMinor: 400000,
            currencyCode: 'USD',

            toAccountId: 'acc-2',
            exchangeRate: '56.25',
            occurredAt: DateTime(2026, 9, 2),
          ),
        ],
      );

      expect(data.lines, hasLength(1));
      expect(data.lines[0].amountMinor, 22500000);
      expect(data.closingBalanceMinor, 22500000);
    });

    test('transfer legs of other accounts are ignored', () {
      final account = _account(openingBalanceMinor: 10000);
      final data = _build(
        account: account,
        transactions: [
          _transaction(
            type: TransactionType.transfer,
            amountMinor: 4000,
            accountId: 'acc-9',
            toAccountId: 'acc-8',
            occurredAt: DateTime(2026, 9, 2),
          ),
        ],
      );

      expect(data.lines, isEmpty);
      expect(data.openingBalanceMinor, 10000);
      expect(data.closingBalanceMinor, 10000);
    });

    test('soft-deleted rows are ignored', () {
      final account = _account(openingBalanceMinor: 10000);
      final data = _build(
        account: account,
        transactions: [
          _transaction(
            type: TransactionType.expense,
            amountMinor: 9999,
            occurredAt: DateTime(2026, 9, 2),
            deletedAt: DateTime(2026, 9, 3),
          ),
        ],
      );

      expect(data.lines, isEmpty);
      expect(data.closingBalanceMinor, 10000);
    });

    test('rows before the account openingDate are ignored', () {
      final account = _account(
        openingBalanceMinor: 10000,
        openingDate: DateTime(2026, 9),
      );
      final data = _build(
        account: account,
        transactions: [
          _transaction(
            type: TransactionType.income,
            amountMinor: 5000,
            occurredAt: DateTime(2026, 8, 20),
          ),
        ],
      );

      expect(data.lines, isEmpty);
      expect(data.openingBalanceMinor, 10000);
      expect(data.closingBalanceMinor, 10000);
    });

    test('empty period has no lines and closing equals opening', () {
      final account = _account(openingBalanceMinor: 1234);
      final data = _build(account: account, transactions: const []);

      expect(data.lines, isEmpty);
      expect(data.openingBalanceMinor, 1234);
      expect(data.closingBalanceMinor, 1234);
    });

    test('closing converges to the live balance over a full period', () {
      final account = _account(openingBalanceMinor: 10000);
      final transactions = [
        _transaction(
          type: TransactionType.income,
          amountMinor: 3000,
          occurredAt: DateTime(2026, 9),
        ),
        _transaction(
          type: TransactionType.transfer,
          amountMinor: 1000,
          toAccountId: 'acc-2',
          transferFeeMinor: 50,
          occurredAt: DateTime(2026, 9, 4),
        ),
        _transaction(
          type: TransactionType.expense,
          amountMinor: 250,
          occurredAt: DateTime(2026, 9, 5),
        ),
      ];
      final data = _build(account: account, transactions: transactions);

      // The same delta semantics as AccountBalance.of: same-currency
      // transfer out with fee.
      final live = AccountBalance.of(account, transactions).minorUnits;
      expect(live, 10000 + 3000 - 1050 - 250);
      expect(data.closingBalanceMinor, live);
    });

    test('rows on the same day order by id for a stable running balance', () {
      _nextId = 1000;
      final account = _account();
      final data = _build(
        account: account,
        transactions: [
          _transaction(
            type: TransactionType.expense,
            amountMinor: 100,
            occurredAt: DateTime(2026, 9, 2),
          ),
          _transaction(
            type: TransactionType.income,
            amountMinor: 500,
            occurredAt: DateTime(2026, 9, 2),
          ),
        ],
      );

      expect(data.lines, hasLength(2));
      expect(data.lines[0].amountMinor, -100);
      expect(data.lines[0].balanceMinor, -100);
      expect(data.lines[1].amountMinor, 500);
      expect(data.lines[1].balanceMinor, 400);
    });
  });
}
