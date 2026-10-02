import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/ai/data/ai_insights_providers.dart';
import 'package:budgetwise/features/ai/domain/monthly_summary.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// Seeds [groceriesBaseline]/[diningBaseline] (oldest → newest) of expenses
/// in the six months before September 2026, plus September spends.
///
/// Pinned "now" is 2026-09-20, so the current month is September 2026
/// and the baseline window is March–August 2026 (month-start day 1).
Future<({String accountId, String groceries, String dining})> _seedLedger(
  AppDatabase db, {
  required List<int> groceriesBaseline,
  required List<int> diningBaseline,
  required int groceriesCurrent,
  required int diningCurrent,
}) async {
  final accountId = await db.accountsDao.createAccount(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'PHP',
  );
  final groceries = await db.categoriesDao.createCategory(
    name: 'Groceries',
    kind: CategoryKind.expense,
  );
  final dining = await db.categoriesDao.createCategory(
    name: 'Dining',
    kind: CategoryKind.expense,
  );

  final current = monthlyPeriod(DateTime(2026, 9, 20));
  final baselineMonths = <DatePeriod>[];
  var cursor = current;
  for (var i = 0; i < 6; i++) {
    cursor = previousMonthlyPeriod(cursor);
    baselineMonths.insert(0, cursor);
  }

  Future<void> expense(
    String categoryId,
    int amountMinor,
    DateTime occurredAt,
  ) => db.transactionsDao.createTransaction(
    type: TransactionType.expense,
    amountMinor: amountMinor,
    currencyCode: 'PHP',
    accountId: accountId,
    categoryId: categoryId,
    occurredAt: occurredAt,
  );

  for (var i = 0; i < 6; i++) {
    await expense(groceries, groceriesBaseline[i], baselineMonths[i].start);
    await expense(dining, diningBaseline[i], baselineMonths[i].start);
  }
  await expense(groceries, groceriesCurrent, current.start);
  await expense(dining, diningCurrent, current.start);
  return (accountId: accountId, groceries: groceries, dining: dining);
}

Future<AiInsightsView?> _readView(ProviderContainer container) async {
  // Warm the currencies first: effectiveReportCurrencyProvider reads the
  // currencies FutureProvider synchronously (same caveat as the reports
  // provider tests).
  await container.read(reportCurrenciesProvider.future);
  return await container.read(aiInsightsViewProvider.future);
}

void main() {
  group('aiInsightsViewProvider (real database)', () {
    late AppDatabase db;
    late ProviderContainer container;

    Future<void> setUpLedger({
      required List<int> groceriesBaseline,
      required List<int> diningBaseline,
      required int groceriesCurrent,
      required int diningCurrent,
    }) async {
      db = openTestDatabase();
      await _seedLedger(
        db,
        groceriesBaseline: groceriesBaseline,
        diningBaseline: diningBaseline,
        groceriesCurrent: groceriesCurrent,
        diningCurrent: diningCurrent,
      );
      container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          reportsMonthStartDayProvider.overrideWithValue(1),
          aiInsightsNowProvider.overrideWithValue(DateTime(2026, 9, 20)),
        ],
      );
    }

    tearDown(() {
      container.dispose();
      return db.close();
    });

    test('detects a flat-baseline and a sigma anomaly from DAO data', () async {
      await setUpLedger(
        // Identical every month → zero variance.
        groceriesBaseline: [100000, 100000, 100000, 100000, 100000, 100000],
        // Mean 100000, σ ≈ 6455.
        diningBaseline: [90000, 110000, 95000, 105000, 100000, 100000],
        groceriesCurrent: 150000,
        diningCurrent: 130000,
      );
      final view = (await _readView(container))!;
      expect(view.currencyCode, 'PHP');
      expect(view.baselineMonthCount, 6);

      expect(view.anomalies, hasLength(2));
      // Flat baselines sort first (conceptually infinite σ).
      final flat = view.anomalies[0];
      expect(flat.categoryName, 'Groceries');
      expect(flat.hasZeroVariance, isTrue);
      expect(flat.currentSpendMinor, 150000);
      expect(flat.baselineMeanMinor, 100000);

      final sigma = view.anomalies[1];
      expect(sigma.categoryName, 'Dining');
      expect(sigma.hasZeroVariance, isFalse);
      expect(sigma.sigmaBasisPoints, greaterThan(20000));

      // Summary: baseline months averaged 200000, September spent 280000.
      final summary = view.summary!;
      expect(summary.direction, SummaryDirection.more);
      expect(summary.averageMinor, 200000);
      expect(summary.totalMinor, 280000);
      expect(summary.changePercent, 40);
    });

    test('steady months produce no anomalies', () async {
      await setUpLedger(
        groceriesBaseline: [100000, 100000, 100000, 100000, 100000, 100000],
        diningBaseline: [90000, 110000, 95000, 105000, 100000, 100000],
        groceriesCurrent: 100000,
        diningCurrent: 100000,
      );
      final view = (await _readView(container))!;
      expect(view.anomalies, isEmpty);
      expect(view.summary!.direction, SummaryDirection.same);
    });

    test('fewer than 3 observed months → no summary, no anomalies', () async {
      db = openTestDatabase();
      final accountId = await db.accountsDao.createAccount(
        name: 'Cash',
        type: AccountType.cash,
        currencyCode: 'PHP',
      );
      final groceries = await db.categoriesDao.createCategory(
        name: 'Groceries',
        kind: CategoryKind.expense,
      );
      Future<void> expense(int amountMinor, DateTime occurredAt) =>
          db.transactionsDao.createTransaction(
            type: TransactionType.expense,
            amountMinor: amountMinor,
            currencyCode: 'PHP',
            accountId: accountId,
            categoryId: groceries,
            occurredAt: occurredAt,
          );
      // Only August (baseline) and September (current) have activity.
      await expense(100000, DateTime(2026, 8, 5));
      await expense(500000, DateTime(2026, 9, 5));
      container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          reportsMonthStartDayProvider.overrideWithValue(1),
          aiInsightsNowProvider.overrideWithValue(DateTime(2026, 9, 20)),
        ],
      );

      final view = (await _readView(container))!;
      expect(view.baselineMonthCount, 1);
      expect(view.anomalies, isEmpty);
      expect(view.summary, isNull);
    });

    test(
      'unobserved baseline months are dropped, not treated as zero',
      () async {
        db = openTestDatabase();
        final accountId = await db.accountsDao.createAccount(
          name: 'Cash',
          type: AccountType.cash,
          currencyCode: 'PHP',
        );
        final groceries = await db.categoriesDao.createCategory(
          name: 'Groceries',
          kind: CategoryKind.expense,
        );
        Future<void> expense(int amountMinor, DateTime occurredAt) =>
            db.transactionsDao.createTransaction(
              type: TransactionType.expense,
              amountMinor: amountMinor,
              currencyCode: 'PHP',
              accountId: accountId,
              categoryId: groceries,
              occurredAt: occurredAt,
            );
        // Activity only in March, April, May (3 of the 6 baseline months).
        await expense(100000, DateTime(2026, 3, 5));
        await expense(100000, DateTime(2026, 4, 5));
        await expense(100000, DateTime(2026, 5, 5));
        await expense(150000, DateTime(2026, 9, 5));
        container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            reportsMonthStartDayProvider.overrideWithValue(1),
            aiInsightsNowProvider.overrideWithValue(DateTime(2026, 9, 20)),
          ],
        );

        final view = (await _readView(container))!;
        // Exactly 3 observed months: enough for a baseline, and the three
        // missing months did not dilute the flat 100000 mean.
        expect(view.baselineMonthCount, 3);
        expect(view.anomalies, hasLength(1));
        expect(view.anomalies.single.hasZeroVariance, isTrue);
        expect(view.anomalies.single.baselineMeanMinor, 100000);
      },
    );
  });
}
