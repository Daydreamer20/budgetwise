import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_database.dart';

/// Ids of the seeded reports dataset.
typedef _SeedIds = ({
  String cash,
  String bank,
  String savings,
  String food,
  String transport,
  String salary,
});

Future<_SeedIds> _seedDataset(AppDatabase db) async {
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
  final savings = await db.accountsDao.createAccount(
    name: 'Savings',
    type: AccountType.bank,
    currencyCode: 'USD',
  );
  final food = await db.categoriesDao.createCategory(
    name: 'Food',
    kind: CategoryKind.expense,
  );
  final transport = await db.categoriesDao.createCategory(
    name: 'Transport',
    kind: CategoryKind.expense,
  );
  final salary = await db.categoriesDao.createCategory(
    name: 'Salary',
    kind: CategoryKind.income,
  );

  Future<void> tx({
    required TransactionType type,
    required int amountMinor,
    required String currencyCode,
    required String accountId,
    required DateTime occurredAt,
    String? toAccountId,
    String? categoryId,
    String? payee,
  }) => db.transactionsDao.createTransaction(
    type: type,
    amountMinor: amountMinor,
    currencyCode: currencyCode,
    accountId: accountId,
    toAccountId: toAccountId,
    categoryId: categoryId,
    payee: payee,
    occurredAt: occurredAt,
  );

  await tx(
    type: TransactionType.expense,
    amountMinor: 10000,
    currencyCode: 'PHP',
    accountId: cash,
    categoryId: food,
    payee: 'Jollibee',
    occurredAt: DateTime(2026, 9, 5),
  );
  await tx(
    type: TransactionType.expense,
    amountMinor: 20000,
    currencyCode: 'PHP',
    accountId: cash,
    categoryId: food,
    payee: 'Jollibee',
    occurredAt: DateTime(2026, 9, 6),
  );
  await tx(
    type: TransactionType.expense,
    amountMinor: 5000,
    currencyCode: 'PHP',
    accountId: bank,
    categoryId: transport,
    payee: 'Grab',
    occurredAt: DateTime(2026, 9, 6),
  );
  await tx(
    type: TransactionType.expense,
    amountMinor: 8000,
    currencyCode: 'USD',
    accountId: savings,
    categoryId: food,
    payee: 'Uber',
    occurredAt: DateTime(2026, 9, 6),
  );
  await tx(
    type: TransactionType.income,
    amountMinor: 100000,
    currencyCode: 'PHP',
    accountId: bank,
    categoryId: salary,
    payee: 'Employer',
    occurredAt: DateTime(2026, 9, 10),
  );
  await tx(
    type: TransactionType.expense,
    amountMinor: 15000,
    currencyCode: 'PHP',
    accountId: cash,
    payee: 'Market',
    occurredAt: DateTime(2026, 9, 12),
  );
  await tx(
    type: TransactionType.expense,
    amountMinor: 3000,
    currencyCode: 'USD',
    accountId: savings,
    categoryId: food,
    payee: 'Jollibee',
    occurredAt: DateTime(2026, 9, 15),
  );
  await tx(
    type: TransactionType.transfer,
    amountMinor: 25000,
    currencyCode: 'PHP',
    accountId: cash,
    toAccountId: bank,
    occurredAt: DateTime(2026, 9, 18),
  );
  await tx(
    type: TransactionType.income,
    amountMinor: 50000,
    currencyCode: 'USD',
    accountId: savings,
    categoryId: salary,
    payee: 'Employer',
    occurredAt: DateTime(2026, 9, 20),
  );
  await tx(
    type: TransactionType.expense,
    amountMinor: 7000,
    currencyCode: 'PHP',
    accountId: cash,
    categoryId: food,
    payee: 'Jollibee',
    occurredAt: DateTime(2026, 10, 2),
  );
  // Soft-deleted: must never appear in aggregates.
  final deletedId = await db.transactionsDao.createTransaction(
    type: TransactionType.expense,
    amountMinor: 9000,
    currencyCode: 'PHP',
    accountId: cash,
    categoryId: food,
    payee: 'Jollibee',
    occurredAt: DateTime(2026, 9, 25),
  );
  await db.transactionsDao.softDeleteTransaction(deletedId);
  await tx(
    type: TransactionType.expense,
    amountMinor: 1200,
    currencyCode: 'PHP',
    accountId: cash,
    categoryId: food,
    payee: 'JOLLIBEE Katipunan',
    occurredAt: DateTime(2026, 9, 8),
  );
  await tx(
    type: TransactionType.expense,
    amountMinor: 1000,
    currencyCode: 'PHP',
    accountId: cash,
    categoryId: food,
    payee: '100% Sure',
    occurredAt: DateTime(2026, 9, 9),
  );
  await tx(
    type: TransactionType.expense,
    amountMinor: 2000,
    currencyCode: 'PHP',
    accountId: cash,
    categoryId: food,
    payee: '100X Store',
    occurredAt: DateTime(2026, 9, 9),
  );

  return (
    cash: cash,
    bank: bank,
    savings: savings,
    food: food,
    transport: transport,
    salary: salary,
  );
}

DatePeriod _september2026() =>
    customPeriod(DateTime(2026, 9), DateTime(2026, 9, 30));

/// Compact comparable form: 'name/currency=total×count', in result order.
List<String> _categories(List<CategoryTotal> totals) => [
  for (final t in totals)
    '${t.categoryName ?? '<none>'}/${t.currencyCode}=${t.totalMinor}x${t.count}',
];

/// Compact comparable form: 'yyyy-mm-dd/currency=total×count'.
List<String> _days(List<DayTotal> totals) {
  String key(DayTotal t) {
    final d = t.day;
    final date =
        '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
    return '$date/${t.currencyCode}=${t.totalMinor}x${t.count}';
  }

  return [for (final t in totals) key(t)];
}

/// Compact comparable form: 'name/currency=total×count'.
List<String> _accounts(List<AccountTotal> totals) => [
  for (final t in totals)
    '${t.accountName}/${t.currencyCode}=${t.totalMinor}x${t.count}',
];

/// Compact comparable form: 'payee/currency=total×count'.
List<String> _payees(List<PayeeTotal> totals) => [
  for (final t in totals)
    '${t.payee}/${t.currencyCode}=${t.totalMinor}x${t.count}',
];

/// Compact comparable form: 'type/currency=total×count'.
List<String> _types(List<TypeTotal> totals) => [
  for (final t in totals)
    '${t.type.name}/${t.currencyCode}=${t.totalMinor}x${t.count}',
];

/// Runs EXPLAIN QUERY PLAN for [dimension]/[filter] and returns the plan
/// detail lines.
Future<List<String>> _queryPlan(
  AppDatabase db,
  ReportDimension dimension,
  ReportFilter filter,
) async {
  final query = db.reportsDao.buildReportQuery(dimension, filter);
  final rows = await db
      .customSelect(
        'EXPLAIN QUERY PLAN ${query.sql}',
        variables: query.variables,
      )
      .get();
  return [for (final row in rows) row.read<String>('detail')];
}

/// The five index names the v4 schema declares on `transactions`.
const _reportIndexNames = <String>{
  'idx_transactions_occurred_at',
  'idx_transactions_account_id',
  'idx_transactions_category_id',
  'idx_transactions_type',
  'idx_transactions_payee',
};

/// Index names present on the `transactions` table.
Future<Set<String>> _transactionIndexes(AppDatabase db) async {
  final rows = await db.customSelect('PRAGMA index_list(transactions)').get();
  return {for (final row in rows) row.read<String>('name')};
}

void main() {
  group('ReportsDao.sumByCategory', () {
    test('aggregates by category with per-currency rows', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      await _seedDataset(db);

      final totals = await db.reportsDao.sumByCategory(const ReportFilter());

      // Ordered by total descending; transfers and the soft-deleted row
      // are excluded; the uncategorized expense lands in '<none>'.
      expect(_categories(totals), [
        'Salary/PHP=100000x1',
        'Salary/USD=50000x1',
        'Food/PHP=41200x6',
        '<none>/PHP=15000x1',
        'Food/USD=11000x2',
        'Transport/PHP=5000x1',
      ]);
    });

    test('filters by period', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      await _seedDataset(db);

      final totals = await db.reportsDao.sumByCategory(
        ReportFilter(period: _september2026()),
      );

      // The 2026-10-02 Food expense is out of range.
      expect(_categories(totals), [
        'Salary/PHP=100000x1',
        'Salary/USD=50000x1',
        'Food/PHP=34200x5',
        '<none>/PHP=15000x1',
        'Food/USD=11000x2',
        'Transport/PHP=5000x1',
      ]);
    });

    test('filters by accounts and categories', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final ids = await _seedDataset(db);

      final byAccount = await db.reportsDao.sumByCategory(
        ReportFilter(accountIds: {ids.cash}),
      );
      expect(_categories(byAccount), [
        'Food/PHP=41200x6',
        '<none>/PHP=15000x1',
      ]);

      final byCategory = await db.reportsDao.sumByCategory(
        ReportFilter(categoryIds: {ids.food}),
      );
      expect(_categories(byCategory), ['Food/PHP=41200x6', 'Food/USD=11000x2']);
    });

    test('filters by type; transfers form their own group', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      await _seedDataset(db);

      final income = await db.reportsDao.sumByCategory(
        const ReportFilter(types: {TransactionType.income}),
      );
      expect(_categories(income), [
        'Salary/PHP=100000x1',
        'Salary/USD=50000x1',
      ]);

      // Transfers carry no category, so they land in the uncategorized row
      // when explicitly requested.
      final transfers = await db.reportsDao.sumByCategory(
        const ReportFilter(types: {TransactionType.transfer}),
      );
      expect(_categories(transfers), ['<none>/PHP=25000x1']);
    });

    test('payee substring filter is case-insensitive', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      await _seedDataset(db);

      final totals = await db.reportsDao.sumByCategory(
        const ReportFilter(payeeContains: 'jolli'),
      );

      expect(_categories(totals), ['Food/PHP=38200x4', 'Food/USD=3000x1']);
    });

    test('payee substring escapes LIKE wildcards', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      await _seedDataset(db);

      // '100%' must match '100% Sure' literally, not '100X Store'.
      final totals = await db.reportsDao.sumByCategory(
        const ReportFilter(payeeContains: '100%'),
      );
      expect(_categories(totals), ['Food/PHP=1000x1']);
    });

    test('empty payee substring behaves like no filter', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      await _seedDataset(db);

      final empty = await db.reportsDao.sumByCategory(
        const ReportFilter(payeeContains: ''),
      );
      final none = await db.reportsDao.sumByCategory(const ReportFilter());
      expect(_categories(empty), _categories(none));
    });

    test('empty result when nothing matches', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      await _seedDataset(db);

      final totals = await db.reportsDao.sumByCategory(
        ReportFilter(
          period: customPeriod(DateTime(2025), DateTime(2025, 12, 31)),
        ),
      );
      expect(totals, isEmpty);
    });
  });

  group('ReportsDao.sumByDay', () {
    test('aggregates by day with per-currency rows, ascending', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      await _seedDataset(db);

      final totals = await db.reportsDao.sumByDay(
        ReportFilter(period: _september2026()),
      );

      expect(_days(totals), [
        '2026-09-05/PHP=10000x1',
        '2026-09-06/PHP=25000x2',
        '2026-09-06/USD=8000x1',
        '2026-09-08/PHP=1200x1',
        '2026-09-09/PHP=3000x2',
        '2026-09-10/PHP=100000x1',
        '2026-09-12/PHP=15000x1',
        '2026-09-15/USD=3000x1',
        '2026-09-20/USD=50000x1',
        // 2026-09-18 has only the transfer (excluded); the soft-deleted
        // 2026-09-25 row is excluded too.
      ]);
    });

    test('transfer-only day appears when transfers are requested', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      await _seedDataset(db);

      final totals = await db.reportsDao.sumByDay(
        const ReportFilter(types: {TransactionType.transfer}),
      );

      expect(_days(totals), ['2026-09-18/PHP=25000x1']);
    });

    test('empty types set matches nothing', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      await _seedDataset(db);

      expect(
        await db.reportsDao.sumByDay(const ReportFilter(types: {})),
        isEmpty,
      );
      expect(
        await db.reportsDao.sumByType(const ReportFilter(types: {})),
        isEmpty,
      );
    });
  });

  group('ReportsDao.sumByAccount', () {
    test('aggregates by account with per-currency rows', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      await _seedDataset(db);

      final totals = await db.reportsDao.sumByAccount(const ReportFilter());

      expect(_accounts(totals), [
        'Bank/PHP=105000x2',
        'Savings/USD=61000x3',
        'Cash/PHP=56200x7',
      ]);
    });

    test('transfer counts once under the source account', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      await _seedDataset(db);

      final totals = await db.reportsDao.sumByAccount(
        const ReportFilter(types: {TransactionType.transfer}),
      );

      // The destination leg is balance math, not a report aggregate.
      expect(_accounts(totals), ['Cash/PHP=25000x1']);
    });

    test('filters by account', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final ids = await _seedDataset(db);

      final totals = await db.reportsDao.sumByAccount(
        ReportFilter(accountIds: {ids.savings}),
      );
      expect(_accounts(totals), ['Savings/USD=61000x3']);
    });
  });

  group('ReportsDao.sumByPayee', () {
    test('aggregates by payee with per-currency rows', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      await _seedDataset(db);

      final totals = await db.reportsDao.sumByPayee(const ReportFilter());

      // The transfer has no payee and is excluded.
      expect(_payees(totals), [
        'Employer/PHP=100000x1',
        'Employer/USD=50000x1',
        'Jollibee/PHP=37000x3',
        'Market/PHP=15000x1',
        'Uber/USD=8000x1',
        'Grab/PHP=5000x1',
        'Jollibee/USD=3000x1',
        '100X Store/PHP=2000x1',
        'JOLLIBEE Katipunan/PHP=1200x1',
        '100% Sure/PHP=1000x1',
      ]);
    });

    test('payee substring filter', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      await _seedDataset(db);

      final totals = await db.reportsDao.sumByPayee(
        const ReportFilter(payeeContains: 'employer'),
      );
      expect(_payees(totals), [
        'Employer/PHP=100000x1',
        'Employer/USD=50000x1',
      ]);
    });

    test('empty result when nothing matches', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      await _seedDataset(db);

      final totals = await db.reportsDao.sumByPayee(
        const ReportFilter(payeeContains: 'no such payee'),
      );
      expect(totals, isEmpty);
    });
  });

  group('ReportsDao.sumByType', () {
    test('aggregates by type with per-currency rows', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      await _seedDataset(db);

      final totals = await db.reportsDao.sumByType(const ReportFilter());

      // Transfers are excluded by the default filter.
      expect(_types(totals), [
        'expense/PHP=61200x8',
        'expense/USD=11000x2',
        'income/PHP=100000x1',
        'income/USD=50000x1',
      ]);
    });

    test('transfers appear only when explicitly requested', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      await _seedDataset(db);

      final totals = await db.reportsDao.sumByType(
        const ReportFilter(types: {TransactionType.transfer}),
      );
      expect(_types(totals), ['transfer/PHP=25000x1']);
    });

    test('period filter applies', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      await _seedDataset(db);

      final totals = await db.reportsDao.sumByType(
        ReportFilter(period: _september2026()),
      );
      expect(_types(totals), [
        'expense/PHP=54200x7',
        'expense/USD=11000x2',
        'income/PHP=100000x1',
        'income/USD=50000x1',
      ]);
    });
  });

  group('ReportsDao composite filters', () {
    test('all filter dimensions combine', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final ids = await _seedDataset(db);

      final filter = ReportFilter(
        period: _september2026(),
        accountIds: {ids.cash},
        categoryIds: {ids.food},
        types: const {TransactionType.expense},
        payeeContains: 'jolli',
      );

      // Only the three September cash Food expenses with a jolli* payee.
      expect(_categories(await db.reportsDao.sumByCategory(filter)), [
        'Food/PHP=31200x3',
      ]);
      expect(_days(await db.reportsDao.sumByDay(filter)), [
        '2026-09-05/PHP=10000x1',
        '2026-09-06/PHP=20000x1',
        '2026-09-08/PHP=1200x1',
      ]);
      expect(_accounts(await db.reportsDao.sumByAccount(filter)), [
        'Cash/PHP=31200x3',
      ]);
      expect(_payees(await db.reportsDao.sumByPayee(filter)), [
        'Jollibee/PHP=30000x2',
        'JOLLIBEE Katipunan/PHP=1200x1',
      ]);
      expect(_types(await db.reportsDao.sumByType(filter)), [
        'expense/PHP=31200x3',
      ]);
    });
  });

  group('ReportsDao indexes', () {
    test('fresh databases create the five report indexes', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      await db.select(db.transactions).get();

      expect(await _transactionIndexes(db), containsAll(_reportIndexNames));
    });

    test('query plans use the report indexes', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final ids = await _seedDataset(db);

      // Bulk rows so the planner considers index access worthwhile.
      for (var i = 0; i < 300; i++) {
        await db.transactionsDao.createTransaction(
          type: TransactionType.expense,
          amountMinor: 100 + i,
          currencyCode: 'PHP',
          accountId: ids.cash,
          occurredAt: DateTime(2026, 9, 1 + (i % 28)),
          payee: 'bulk $i',
        );
      }

      Future<void> expectIndex(
        ReportDimension dimension,
        ReportFilter filter,
      ) async {
        final plan = await _queryPlan(db, dimension, filter);
        expect(
          plan.any(
            (line) =>
                line.contains('USING INDEX') &&
                _reportIndexNames.any(line.contains),
          ),
          isTrue,
          reason:
              'plan for $dimension did not use a report index:\n'
              '${plan.join('\n')}',
        );
      }

      await expectIndex(
        ReportDimension.day,
        ReportFilter(period: _september2026()),
      );
      await expectIndex(
        ReportDimension.category,
        ReportFilter(accountIds: {ids.cash}, period: _september2026()),
      );
      await expectIndex(
        ReportDimension.account,
        ReportFilter(categoryIds: {ids.food}),
      );
      await expectIndex(
        ReportDimension.payee,
        const ReportFilter(payeeContains: 'bulk'),
      );
      await expectIndex(ReportDimension.type, const ReportFilter());
    });

    test(
      'with statistics the date-range query uses the occurred_at index',
      () async {
        final db = openTestDatabase();
        addTearDown(db.close);
        final ids = await _seedDataset(db);

        for (var i = 0; i < 300; i++) {
          await db.transactionsDao.createTransaction(
            type: TransactionType.expense,
            amountMinor: 100 + i,
            currencyCode: 'PHP',
            accountId: ids.cash,
            occurredAt: DateTime(2026, 9, 1 + (i % 28)),
            payee: 'bulk $i',
          );
        }
        await db.customStatement('ANALYZE transactions');

        final plan = await _queryPlan(
          db,
          ReportDimension.day,
          ReportFilter(period: _september2026()),
        );
        expect(
          plan.any(
            (line) => line.contains('USING INDEX idx_transactions_occurred_at'),
          ),
          isTrue,
          reason: 'expected the occurred_at range index:\n${plan.join('\n')}',
        );
      },
    );
  });

  group('ReportsDao.largestTransaction', () {
    test('returns the largest matching row with its details', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      await _seedDataset(db);

      final biggest = await db.reportsDao.largestTransaction(
        ReportFilter(
          period: _september2026(),
          types: const {TransactionType.expense},
        ),
        currencyCode: 'PHP',
      );

      expect(biggest, isNotNull);
      expect(biggest!.amountMinor, 20000);
      expect(biggest.currencyCode, 'PHP');
      expect(biggest.occurredAt, DateTime(2026, 9, 6));
      expect(biggest.payee, 'Jollibee');
      expect(biggest.categoryName, 'Food');
    });

    test('excludes transfers unless explicitly included', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      await _seedDataset(db);

      // The 25000 PHP transfer is larger than the biggest expense
      // (20000) — the default filter must still return the expense.
      final expense = await db.reportsDao.largestTransaction(
        ReportFilter(
          period: _september2026(),
          types: const {TransactionType.expense},
        ),
        currencyCode: 'PHP',
      );
      expect(expense!.amountMinor, 20000);

      final transfer = await db.reportsDao.largestTransaction(
        ReportFilter(
          period: _september2026(),
          types: const {TransactionType.transfer},
        ),
        currencyCode: 'PHP',
      );
      expect(transfer!.amountMinor, 25000);
      expect(transfer.payee, isNull);
      expect(transfer.categoryName, isNull);
    });

    test('scopes to the requested currency without converting', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      await _seedDataset(db);

      final biggest = await db.reportsDao.largestTransaction(
        ReportFilter(
          period: _september2026(),
          types: const {TransactionType.expense},
        ),
        currencyCode: 'USD',
      );
      expect(biggest!.amountMinor, 8000);
      expect(biggest.payee, 'Uber');
    });

    test('equal amounts tie-break toward the earlier date', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final ids = await _seedDataset(db);

      // Matches the dataset's existing 20000 expense (2026-09-06).
      await db.transactionsDao.createTransaction(
        type: TransactionType.expense,
        amountMinor: 20000,
        currencyCode: 'PHP',
        accountId: ids.cash,
        categoryId: ids.food,
        payee: 'TieTest',
        occurredAt: DateTime(2026, 9, 7),
      );

      final biggest = await db.reportsDao.largestTransaction(
        ReportFilter(
          period: _september2026(),
          types: const {TransactionType.expense},
        ),
        currencyCode: 'PHP',
      );
      expect(biggest!.amountMinor, 20000);
      expect(biggest.occurredAt, DateTime(2026, 9, 6));
      expect(biggest.payee, 'Jollibee');
    });

    test('returns null when nothing matches', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      await _seedDataset(db);

      // A currency with no rows at all.
      expect(
        await db.reportsDao.largestTransaction(
          const ReportFilter(),
          currencyCode: 'EUR',
        ),
        isNull,
      );
      // A period holding only the soft-deleted row.
      expect(
        await db.reportsDao.largestTransaction(
          ReportFilter(
            period: customPeriod(DateTime(2026, 9, 25), DateTime(2026, 9, 25)),
          ),
          currencyCode: 'PHP',
        ),
        isNull,
      );
    });
  });

  group('ReportsDao result value objects', () {
    test('ReportFilter equality, hashCode and defaults', () {
      const a = ReportFilter();
      const b = ReportFilter();
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(
        a.types,
        equals({TransactionType.expense, TransactionType.income}),
      );
      final c = ReportFilter(
        period: DatePeriod(
          start: DateTime(2026, 9, 15),
          end: DateTime(2026, 9, 20),
        ),
        accountIds: const {'a1'},
        categoryIds: const {'c1'},
        types: const {TransactionType.transfer},
        payeeContains: 'jollibee',
      );
      expect(c, isNot(equals(a)));
      expect(
        c,
        equals(
          ReportFilter(
            period: DatePeriod(
              start: DateTime(2026, 9, 15),
              end: DateTime(2026, 9, 20),
            ),
            accountIds: const {'a1'},
            categoryIds: const {'c1'},
            types: const {TransactionType.transfer},
            payeeContains: 'jollibee',
          ),
        ),
      );
      expect(c.toString(), contains('ReportFilter'));
    });

    test('CategoryTotal equality, hashCode and toString', () {
      const a = CategoryTotal(
        categoryId: 'c1',
        categoryName: 'Food',
        currencyCode: 'PHP',
        totalMinor: 10000,
        count: 3,
      );
      const b = CategoryTotal(
        categoryId: 'c1',
        categoryName: 'Food',
        currencyCode: 'PHP',
        totalMinor: 10000,
        count: 3,
      );
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a.toString(), equals('CategoryTotal(Food, PHP, 10000, n=3)'));
      const different = CategoryTotal(
        categoryId: 'c1',
        categoryName: 'Food',
        currencyCode: 'PHP',
        totalMinor: 10001,
        count: 3,
      );
      expect(a, isNot(equals(different)));
      // Uncategorized rows carry nulls.
      const uncategorized = CategoryTotal(
        categoryId: null,
        categoryName: null,
        currencyCode: 'PHP',
        totalMinor: 500,
        count: 1,
      );
      expect(
        uncategorized,
        equals(
          const CategoryTotal(
            categoryId: null,
            categoryName: null,
            currencyCode: 'PHP',
            totalMinor: 500,
            count: 1,
          ),
        ),
      );
    });

    test('DayTotal equality, hashCode and toString', () {
      final a = DayTotal(
        day: _d(2026, 9, 5),
        currencyCode: 'PHP',
        totalMinor: 2500,
        count: 2,
      );
      final b = DayTotal(
        day: _d(2026, 9, 5),
        currencyCode: 'PHP',
        totalMinor: 2500,
        count: 2,
      );
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(
        a.toString(),
        equals('DayTotal(${_d(2026, 9, 5)}, PHP, 2500, n=2)'),
      );
      final differentDay = DayTotal(
        day: _d(2026, 9, 6),
        currencyCode: 'PHP',
        totalMinor: 2500,
        count: 2,
      );
      expect(a, isNot(equals(differentDay)));
    });

    test('AccountTotal equality, hashCode and toString', () {
      const a = AccountTotal(
        accountId: 'a1',
        accountName: 'Cash',
        currencyCode: 'PHP',
        totalMinor: 7500,
        count: 4,
      );
      const b = AccountTotal(
        accountId: 'a1',
        accountName: 'Cash',
        currencyCode: 'PHP',
        totalMinor: 7500,
        count: 4,
      );
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a.toString(), contains('Cash'));
      const different = AccountTotal(
        accountId: 'a2',
        accountName: 'Cash',
        currencyCode: 'PHP',
        totalMinor: 7500,
        count: 4,
      );
      expect(a, isNot(equals(different)));
    });

    test('PayeeTotal equality, hashCode and toString', () {
      const a = PayeeTotal(
        payee: 'Jollibee',
        currencyCode: 'PHP',
        totalMinor: 1200,
        count: 2,
      );
      const b = PayeeTotal(
        payee: 'Jollibee',
        currencyCode: 'PHP',
        totalMinor: 1200,
        count: 2,
      );
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a.toString(), contains('Jollibee'));
      const different = PayeeTotal(
        payee: 'McDo',
        currencyCode: 'PHP',
        totalMinor: 1200,
        count: 2,
      );
      expect(a, isNot(equals(different)));
    });

    test('TypeTotal equality, hashCode and toString', () {
      const a = TypeTotal(
        type: TransactionType.expense,
        currencyCode: 'PHP',
        totalMinor: 30000,
        count: 7,
      );
      const b = TypeTotal(
        type: TransactionType.expense,
        currencyCode: 'PHP',
        totalMinor: 30000,
        count: 7,
      );
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a.toString(), equals('TypeTotal(expense, PHP, 30000, n=7)'));
      const different = TypeTotal(
        type: TransactionType.income,
        currencyCode: 'PHP',
        totalMinor: 30000,
        count: 7,
      );
      expect(a, isNot(equals(different)));
    });

    test('LargestTransaction equality, hashCode and toString', () {
      final a = LargestTransaction(
        transactionId: 't1',
        amountMinor: 99999,
        currencyCode: 'PHP',
        occurredAt: _d(2026, 9, 12),
        payee: 'Landlord',
        note: 'rent',
        categoryId: 'c1',
        categoryName: 'Housing',
      );
      final b = LargestTransaction(
        transactionId: 't1',
        amountMinor: 99999,
        currencyCode: 'PHP',
        occurredAt: _d(2026, 9, 12),
        payee: 'Landlord',
        note: 'rent',
        categoryId: 'c1',
        categoryName: 'Housing',
      );
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a.toString(), contains('t1'));
      final different = LargestTransaction(
        transactionId: 't2',
        amountMinor: 99999,
        currencyCode: 'PHP',
        occurredAt: _d(2026, 9, 12),
      );
      expect(a, isNot(equals(different)));
    });
  });
}

DateTime _d(int year, int month, [int day = 1]) => DateTime(year, month, day);
