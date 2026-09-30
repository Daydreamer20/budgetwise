import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/transactions/domain/transaction_groups.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

Future<String> _seedAccount(AppDatabase db) => db.accountsDao.createAccount(
  name: 'Cash',
  type: AccountType.cash,
  currencyCode: 'USD',
);

Future<void> _expense(
  AppDatabase db,
  String accountId,
  int amountMinor,
  DateTime occurredAt,
) => db.transactionsDao.createTransaction(
  type: TransactionType.expense,
  amountMinor: amountMinor,
  currencyCode: 'USD',
  accountId: accountId,
  occurredAt: occurredAt,
);

void main() {
  group('watchTransactions limit', () {
    test('caps rows newest first', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final accountId = await _seedAccount(db);
      final today = dateOnly(DateTime.now());
      for (var i = 0; i < 7; i++) {
        await _expense(
          db,
          accountId,
          100,
          DateTime(today.year, today.month, today.day - i),
        );
      }
      final rows = await db.transactionsDao.watchTransactions(limit: 5).first;
      expect(rows, hasLength(5));
      // Newest first: today's row has the largest occurredAt.
      expect(rows.first.occurredAt, dateOnly(DateTime.now()));
    });

    test('period window keeps month boundaries', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final accountId = await _seedAccount(db);
      final period = monthlyPeriod(DateTime.now());
      await _expense(db, accountId, 1000, period.start);
      await _expense(db, accountId, 2000, period.end);
      // First instant outside the window (exclusive `to`).
      await _expense(db, accountId, 3000, dayAfter(period.end));

      final rows = await db.transactionsDao
          .watchTransactions(from: period.start, to: dayAfter(period.end))
          .first;
      expect(rows, hasLength(2));
      final totals = summarizeByCurrency(rows);
      expect(totals['USD']!.expenseMinor, 3000);
    });
  });

  group('dashboard current-period totals', () {
    test('sums the current period per currency', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final accountId = await _seedAccount(db);
      final today = dateOnly(DateTime.now());
      final period = monthlyPeriod(today);
      await _expense(db, accountId, 1000, today);
      await db.transactionsDao.createTransaction(
        type: TransactionType.income,
        amountMinor: 5000,
        currencyCode: 'USD',
        accountId: accountId,
        occurredAt: today,
      );
      // Previous month is outside the current period.
      await _expense(db, accountId, 7000, previousMonthlyPeriod(period).start);

      // Same pipeline as dashboardTotalsProvider: the DAO period window
      // feeds summarizeByCurrency.
      final rows = await db.transactionsDao
          .watchTransactions(from: period.start, to: dayAfter(period.end))
          .first;
      final totals = summarizeByCurrency(rows);
      expect(totals['USD']!.incomeMinor, 5000);
      expect(totals['USD']!.expenseMinor, 1000);
      expect(totals['USD']!.netMinor, 4000);
    });

    test('empty period yields no totals', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final period = monthlyPeriod(DateTime.now());
      final rows = await db.transactionsDao
          .watchTransactions(from: period.start, to: dayAfter(period.end))
          .first;
      expect(summarizeByCurrency(rows), isEmpty);
    });
  });
}
