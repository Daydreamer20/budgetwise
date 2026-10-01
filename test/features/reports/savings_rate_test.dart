import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:budgetwise/features/reports/domain/report_view_models.dart';
import 'package:budgetwise/features/reports/domain/savings_rate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

MonthBarBucket _bucket(int incomeMinor, int expenseMinor, {DateTime? start}) =>
    MonthBarBucket(
      period: DatePeriod(
        start: start ?? DateTime(2026, 9),
        end: DateTime(2026, 10),
      ),
      incomeMinor: incomeMinor,
      expenseMinor: expenseMinor,
    );

void main() {
  group('savingsRateBasisPoints', () {
    test('computes (income - expense) / income in basis points', () {
      // 40000 / 50000 = 80.0%.
      expect(savingsRateBasisPoints(50000, 10000), 8000);
    });

    test('returns 10000 when there is no expense', () {
      expect(savingsRateBasisPoints(25000, 0), 10000);
    });

    test('returns 0 at break-even', () {
      expect(savingsRateBasisPoints(30000, 30000), 0);
    });

    test('goes negative on overspend', () {
      // -10000 / 50000 = -20.0%.
      expect(savingsRateBasisPoints(50000, 60000), -2000);
    });

    test('returns 0 when both income and expense are zero', () {
      expect(savingsRateBasisPoints(0, 0), 0);
    });

    test('returns null (undefined) for zero income with expense', () {
      expect(savingsRateBasisPoints(0, 5000), isNull);
    });

    test('rounds half away from zero with exact integer math', () {
      // 2/3 = 66.666…% -> 6667; 1/3 = 33.333…% -> 3333.
      expect(savingsRateBasisPoints(3, 1), 6667);
      expect(savingsRateBasisPoints(3, 2), 3333);
      // -1/6 = -16.666…% -> -1667.
      expect(savingsRateBasisPoints(6, 7), -1667);
      // An exact half rounds away from zero in both directions.
      expect(savingsRateBasisPoints(20000, 19999), 1);
      expect(savingsRateBasisPoints(20000, 20001), -1);
    });
  });

  group('buildSavingsRateView', () {
    test('rates each month and weights the overall by totals', () {
      final view = buildSavingsRateView(
        buckets: [
          // 80.0%.
          _bucket(50000, 10000, start: DateTime(2026, 9)),
          // -50.0%.
          _bucket(30000, 45000, start: DateTime(2026, 8)),
          // No activity: 0%.
          _bucket(0, 0, start: DateTime(2026, 7)),
        ],
        currencyCode: 'USD',
      );

      expect(view.currencyCode, 'USD');
      expect(view.months, hasLength(3));
      expect(view.months[0].rateBasisPoints, 8000);
      expect(view.months[1].rateBasisPoints, -5000);
      expect(view.months[2].rateBasisPoints, 0);
      expect(view.months[0].period.start, DateTime(2026, 9));
      // Overall is weighted, not averaged: 25000/80000 = 31.25% -> 3125.
      expect(view.overallBasisPoints, 3125);
      expect(view.isEmpty, isFalse);
    });

    test('marks undefined months and the overall as null', () {
      final view = buildSavingsRateView(
        buckets: [_bucket(0, 4000)],
        currencyCode: 'USD',
      );

      expect(view.months.single.rateBasisPoints, isNull);
      expect(view.overallBasisPoints, isNull);
      expect(view.isEmpty, isFalse);
    });

    test('is empty when there is no income and no expense', () {
      final view = buildSavingsRateView(
        buckets: [_bucket(0, 0), _bucket(0, 0)],
        currencyCode: 'USD',
      );

      expect(view.isEmpty, isTrue);
      expect(view.overallBasisPoints, 0);
    });

    test('is empty with no buckets at all', () {
      final view = buildSavingsRateView(buckets: const [], currencyCode: 'USD');

      expect(view.isEmpty, isTrue);
      expect(view.months, isEmpty);
    });
  });

  group('savingsRateViewProvider', () {
    late AppDatabase db;
    late ProviderContainer container;

    setUp(() async {
      db = openTestDatabase();
      container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          reportsMonthStartDayProvider.overrideWithValue(1),
        ],
      );
    });

    tearDown(() {
      container.dispose();
      return db.close();
    });

    Future<void> tx({
      required String accountId,
      required TransactionType type,
      required int amountMinor,
      required DateTime occurredAt,
      String? categoryId,
    }) => db.transactionsDao.createTransaction(
      type: type,
      amountMinor: amountMinor,
      currencyCode: 'USD',
      accountId: accountId,
      categoryId: categoryId,
      occurredAt: occurredAt,
    );

    Future<void> seedTwoMonths() async {
      final accountId = await db.accountsDao.createAccount(
        name: 'Cash',
        type: AccountType.cash,
        currencyCode: 'USD',
      );
      final food = await db.categoriesDao.createCategory(
        name: 'Food',
        kind: CategoryKind.expense,
      );
      final salary = await db.categoriesDao.createCategory(
        name: 'Salary',
        kind: CategoryKind.income,
      );

      final today = dateOnly(DateTime.now());
      final thisMonth = monthlyPeriod(today);
      final lastMonth = previousMonthlyPeriod(thisMonth);

      await tx(
        accountId: accountId,
        type: TransactionType.income,
        amountMinor: 50000,
        occurredAt: thisMonth.start,
        categoryId: salary,
      );
      await tx(
        accountId: accountId,
        type: TransactionType.expense,
        amountMinor: 10000,
        occurredAt: thisMonth.start,
        categoryId: food,
      );
      await tx(
        accountId: accountId,
        type: TransactionType.income,
        amountMinor: 30000,
        occurredAt: lastMonth.start,
        categoryId: salary,
      );
      await tx(
        accountId: accountId,
        type: TransactionType.expense,
        amountMinor: 6000,
        occurredAt: lastMonth.start,
        categoryId: food,
      );
    }

    Future<SavingsRateView?> readView() async {
      // Warm the currencies first: effectiveReportCurrencyProvider reads
      // the currencies FutureProvider synchronously, so without this the
      // view provider would see an empty currency list on first read
      // (widgets re-run it when the currencies resolve).
      await container.read(reportCurrenciesProvider.future);
      return await container.read(savingsRateViewProvider.future);
    }

    test('derives per-month and overall rates from the bar buckets', () async {
      await seedTwoMonths();
      final view = await readView();

      expect(view, isNotNull);
      expect(view!.currencyCode, 'USD');
      // Default selection is the last 6 months.
      expect(view.months, hasLength(6));

      final today = dateOnly(DateTime.now());
      final thisMonth = monthlyPeriod(today);
      final lastMonth = previousMonthlyPeriod(thisMonth);
      SavingsRateMonth byStart(DateTime start) =>
          view.months.singleWhere((m) => m.period.start == start);

      expect(byStart(thisMonth.start).rateBasisPoints, 8000);
      expect(byStart(lastMonth.start).rateBasisPoints, 8000);
      // The other four months have no activity: 0%.
      final quiet = view.months.where(
        (m) =>
            m.period.start != thisMonth.start &&
            m.period.start != lastMonth.start,
      );
      expect(quiet.map((m) => m.rateBasisPoints), everyElement(0));
      // Overall: 64000 / 80000 = 80.0%.
      expect(view.overallBasisPoints, 8000);
      expect(view.isEmpty, isFalse);
    });

    test('returns null on a fresh database (no currency)', () async {
      expect(await readView(), isNull);
    });
  });
}
