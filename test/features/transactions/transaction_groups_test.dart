import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/features/transactions/domain/transaction_groups.dart';
import 'package:flutter_test/flutter_test.dart';

Transaction _tx({
  required String id,
  required TransactionType type,
  required int amountMinor,
  required DateTime occurredAt,
  String currencyCode = 'USD',
  String? toAccountId,
}) {
  final now = DateTime(2026, 10, 1, 12);
  return Transaction(
    id: id,
    type: type,
    amountMinor: amountMinor,
    currencyCode: currencyCode,
    accountId: 'acc',
    toAccountId: toAccountId,
    occurredAt: occurredAt,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  group('groupTransactionsByDay', () {
    test('groups by calendar day, newest day first', () {
      final txs = [
        _tx(
          id: 'a',
          type: TransactionType.expense,
          amountMinor: 100,
          occurredAt: DateTime(2026, 9, 30, 18),
        ),
        _tx(
          id: 'b',
          type: TransactionType.expense,
          amountMinor: 200,
          occurredAt: DateTime(2026, 10, 1, 9),
        ),
        _tx(
          id: 'c',
          type: TransactionType.income,
          amountMinor: 300,
          occurredAt: DateTime(2026, 9, 30, 8),
        ),
      ];

      final groups = groupTransactionsByDay(txs);

      expect(groups, hasLength(2));
      expect(groups[0].date, DateTime(2026, 10));
      expect(groups[0].transactions.map((t) => t.id).toList(), ['b']);
      expect(groups[1].date, DateTime(2026, 9, 30));
      // Same-day transactions keep their input (occurredAt-descending) order.
      expect(groups[1].transactions.map((t) => t.id).toList(), ['a', 'c']);
    });

    test('splits at the month boundary', () {
      final txs = [
        _tx(
          id: 'oct',
          type: TransactionType.expense,
          amountMinor: 100,
          occurredAt: DateTime(2026, 10),
        ),
        _tx(
          id: 'sep',
          type: TransactionType.expense,
          amountMinor: 100,
          occurredAt: DateTime(2026, 9, 30, 23, 59),
        ),
      ];

      final groups = groupTransactionsByDay(txs);

      expect(groups.map((g) => g.date), [
        DateTime(2026, 10),
        DateTime(2026, 9, 30),
      ]);
    });

    test('empty input yields no groups', () {
      expect(groupTransactionsByDay(const []), isEmpty);
    });
  });

  group('summarizeByCurrency', () {
    test('sums income and expenses with signed net', () {
      final txs = [
        _tx(
          id: 'e1',
          type: TransactionType.expense,
          amountMinor: 1000,
          occurredAt: DateTime(2026, 10),
        ),
        _tx(
          id: 'i1',
          type: TransactionType.income,
          amountMinor: 5000,
          occurredAt: DateTime(2026, 10),
        ),
        _tx(
          id: 'e2',
          type: TransactionType.expense,
          amountMinor: 2000,
          occurredAt: DateTime(2026, 10),
        ),
      ];

      final totals = summarizeByCurrency(txs);

      expect(totals.keys, ['USD']);
      expect(totals['USD']!.incomeMinor, 5000);
      expect(totals['USD']!.expenseMinor, 3000);
      expect(totals['USD']!.netMinor, 2000);
    });

    test('transfers are excluded from income and expenses', () {
      final txs = [
        _tx(
          id: 't1',
          type: TransactionType.transfer,
          amountMinor: 99999,
          occurredAt: DateTime(2026, 10),
          toAccountId: 'other',
        ),
      ];

      expect(summarizeByCurrency(txs), isEmpty);
    });

    test('totals are kept per currency', () {
      final txs = [
        _tx(
          id: 'usd',
          type: TransactionType.expense,
          amountMinor: 100,
          occurredAt: DateTime(2026, 10),
        ),
        _tx(
          id: 'jpy',
          type: TransactionType.expense,
          amountMinor: 500,
          currencyCode: 'JPY',
          occurredAt: DateTime(2026, 10),
        ),
      ];

      final totals = summarizeByCurrency(txs);

      expect(totals.keys, {'USD', 'JPY'});
      expect(totals['USD']!.expenseMinor, 100);
      expect(totals['JPY']!.expenseMinor, 500);
      expect(totals['JPY']!.netMinor, -500);
    });

    test('day groups carry the day totals', () {
      final txs = [
        _tx(
          id: 'e1',
          type: TransactionType.expense,
          amountMinor: 1000,
          occurredAt: DateTime(2026, 10),
        ),
        _tx(
          id: 't1',
          type: TransactionType.transfer,
          amountMinor: 5000,
          occurredAt: DateTime(2026, 10),
          toAccountId: 'other',
        ),
      ];

      final groups = groupTransactionsByDay(txs);

      expect(groups, hasLength(1));
      // The transfer appears in the day's list but not in its totals.
      expect(groups.single.transactions, hasLength(2));
      expect(groups.single.totals['USD']!.expenseMinor, 1000);
      expect(groups.single.totals['USD']!.incomeMinor, 0);
    });
  });

  group('SignedTotals', () {
    test('adds totals of the same currency', () {
      const a = SignedTotals(incomeMinor: 100, expenseMinor: 40);
      const b = SignedTotals(incomeMinor: 50, expenseMinor: 10);
      final sum = a + b;
      expect(sum.incomeMinor, 150);
      expect(sum.expenseMinor, 50);
      expect(sum.netMinor, 100);
    });
  });
}
