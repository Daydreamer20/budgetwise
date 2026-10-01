import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/calendar/data/calendar_providers.dart';
import 'package:budgetwise/features/calendar/domain/calendar_heat.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

final DatePeriod _september2026 = customPeriod(
  DateTime(2026, 9),
  DateTime(2026, 9, 30),
);

/// Seeds two PHP accounts, one expense category, and one transaction per
/// type across three September days. Returns the ids (unused here — the
/// assertions read through the providers).
Future<void> _seed(AppDatabase db) async {
  final cash = await db.accountsDao.createAccount(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'PHP',
  );
  final bank = await db.accountsDao.createAccount(
    name: 'Bank',
    type: AccountType.bank,
    currencyCode: 'PHP',
  );
  final food = await db.categoriesDao.createCategory(
    name: 'Food',
    kind: CategoryKind.expense,
  );
  Future<void> tx({
    required TransactionType type,
    required int amountMinor,
    required DateTime occurredAt,
    String? toAccountId,
  }) => db.transactionsDao.createTransaction(
    type: type,
    amountMinor: amountMinor,
    currencyCode: 'PHP',
    accountId: cash,
    toAccountId: toAccountId,
    categoryId: type == TransactionType.transfer ? null : food,
    occurredAt: occurredAt,
  );

  await tx(
    type: TransactionType.expense,
    amountMinor: 10000,
    occurredAt: DateTime(2026, 9, 5),
  );
  await tx(
    type: TransactionType.expense,
    amountMinor: 5000,
    occurredAt: DateTime(2026, 9, 5),
  );
  await tx(
    type: TransactionType.income,
    amountMinor: 20000,
    occurredAt: DateTime(2026, 9, 6),
  );
  await tx(
    type: TransactionType.transfer,
    amountMinor: 7000,
    occurredAt: DateTime(2026, 9, 7),
    toAccountId: bank,
  );
}

void main() {
  group('calendar providers', () {
    test('calendarMonthProvider anchors on the month-start day and steps', () {
      final container = ProviderContainer(
        overrides: [reportsMonthStartDayProvider.overrideWithValue(15)],
      );
      addTearDown(container.dispose);

      final now = DateTime.now();
      expect(
        container.read(calendarMonthProvider),
        monthlyPeriod(now, monthStartDay: 15),
      );

      container.read(calendarMonthOffsetProvider.notifier).state = -1;
      expect(
        container.read(calendarMonthProvider),
        previousMonthlyPeriod(
          monthlyPeriod(now, monthStartDay: 15),
          monthStartDay: 15,
        ),
      );
    });

    test(
      'calendarMonthViewProvider aggregates the DAO day totals per type',
      () async {
        final db = openTestDatabase();
        try {
          await _seed(db);
          final container = ProviderContainer(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              calendarMonthProvider.overrideWithValue(_september2026),
              reportCurrenciesProvider.overrideWithValue(
                const AsyncValue.data(['PHP']),
              ),
            ],
          );
          addTearDown(container.dispose);

          final view = await container.read(calendarMonthViewProvider.future);

          expect(view, isNotNull);
          expect(view!.currencyCode, 'PHP');
          expect(view.days.length, 30);
          // Both expenses land on Sep 5 and sum.
          final sep5 = view.days[4];
          expect(sep5.expenseMinor, 15000);
          expect(sep5.expenseCount, 2);
          // Income and transfer days show dots but no heat.
          expect(view.days[5].incomeCount, 1);
          expect(view.days[5].expenseMinor, 0);
          expect(view.days[6].transferCount, 1);
          expect(view.days[6].expenseMinor, 0);
          // The busiest day normalizes to the top bucket.
          expect(view.maxExpenseMinor, 15000);
          expect(view.heatBucketFor(sep5), maxHeatBucket);
          expect(view.heatBucketFor(view.days[5]), 0);
        } finally {
          await db.close();
        }
      },
    );

    test('the day window selects exactly one calendar day', () async {
      // The day-sheet provider is a one-line pass-through over this DAO
      // window (stream providers cannot be awaited on a raw container —
      // see the dashboard data tests), so the window itself is asserted
      // here: [from] inclusive, [to] exclusive.
      final db = openTestDatabase();
      try {
        await _seed(db);
        final day = DateTime(2026, 9, 5);
        final rows = await db.transactionsDao
            .watchTransactions(from: day, to: dayAfter(day))
            .first;
        expect(rows.length, 2);
        expect(
          rows.map((t) => t.amountMinor).toList(),
          containsAll([10000, 5000]),
        );

        final empty = await db.transactionsDao
            .watchTransactions(
              from: DateTime(2026, 9, 8),
              to: dayAfter(DateTime(2026, 9, 8)),
            )
            .first;
        expect(empty, isEmpty);
      } finally {
        await db.close();
      }
    });
  });
}
