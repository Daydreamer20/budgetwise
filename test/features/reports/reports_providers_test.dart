import 'dart:async';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/budgets.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:budgetwise/features/reports/domain/report_periods.dart';
import 'package:budgetwise/features/reports/domain/report_view_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// Seeds one account, three categories, and transactions in the current
/// and previous month-start-day months (month-start day 1).
Future<void> _seedTwoMonths(AppDatabase db) async {
  final accountId = await db.accountsDao.createAccount(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'PHP',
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

  final today = dateOnly(DateTime.now());
  final thisMonth = monthlyPeriod(today);
  final lastMonth = previousMonthlyPeriod(thisMonth);

  Future<void> tx({
    required TransactionType type,
    required int amountMinor,
    required DateTime occurredAt,
    String? categoryId,
  }) => db.transactionsDao.createTransaction(
    type: type,
    amountMinor: amountMinor,
    currencyCode: 'PHP',
    accountId: accountId,
    categoryId: categoryId,
    occurredAt: occurredAt,
  );

  await tx(
    type: TransactionType.expense,
    amountMinor: 10000,
    occurredAt: thisMonth.start,
    categoryId: food,
  );
  await tx(
    type: TransactionType.income,
    amountMinor: 50000,
    occurredAt: thisMonth.start,
    categoryId: salary,
  );
  await tx(
    type: TransactionType.expense,
    amountMinor: 4000,
    occurredAt: lastMonth.start,
    categoryId: food,
  );
  await tx(
    type: TransactionType.expense,
    amountMinor: 2000,
    occurredAt: lastMonth.start,
    categoryId: transport,
  );
  await tx(
    type: TransactionType.income,
    amountMinor: 30000,
    occurredAt: lastMonth.start,
    categoryId: salary,
  );
}

void main() {
  group('report period selection drives the chart providers', () {
    late AppDatabase db;
    late ProviderContainer container;

    setUp(() async {
      db = openTestDatabase();
      await _seedTwoMonths(db);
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

    Future<int> donutTotal() async {
      // Warm the currencies first: effectiveReportCurrencyProvider reads
      // the currencies FutureProvider synchronously, so without this the
      // view providers would see an empty currency list on first read
      // (widgets re-run them when the currencies resolve).
      await container.read(reportCurrenciesProvider.future);
      final view = await container.read(donutViewProvider.future);
      return view!.totalMinor;
    }

    Future<void> warmComparison() =>
        container.read(reportCurrenciesProvider.future);

    void select(ReportPeriodPreset preset) {
      container.read(reportPeriodSelectionProvider.notifier).state =
          ReportPeriodSelection(preset: preset);
    }

    test('default last-6-months window aggregates both months', () async {
      expect(
        container.read(reportPeriodSelectionProvider).preset,
        ReportPeriodPreset.last6Months,
      );
      expect(await donutTotal(), 16000);
    });

    test('selecting this month re-runs the donut with the new range', () async {
      select(ReportPeriodPreset.thisMonth);
      expect(await donutTotal(), 10000);

      final bars = await container.read(incomeExpenseBarsViewProvider.future);
      final buckets = bars!.buckets;
      expect(buckets, hasLength(1));
      expect(buckets.single.expenseMinor, 10000);
      expect(buckets.single.incomeMinor, 50000);
    });

    test('selecting last month re-runs the donut with the new range', () async {
      select(ReportPeriodPreset.lastMonth);
      expect(await donutTotal(), 6000);
    });

    test('all time aggregates everything', () async {
      select(ReportPeriodPreset.allTime);
      expect(await donutTotal(), 16000);
      expect(container.read(reportWindowProvider), isNull);
      // The bounded window caps the bar buckets at 12 months.
      final buckets = container.read(reportBarBucketsProvider);
      expect(buckets.length, lessThanOrEqualTo(12));
    });

    test('custom range filters to its dates', () async {
      final today = dateOnly(DateTime.now());
      final lastMonth = previousMonthlyPeriod(monthlyPeriod(today));
      container
          .read(reportPeriodSelectionProvider.notifier)
          .state = ReportPeriodSelection(
        preset: ReportPeriodPreset.custom,
        customStart: lastMonth.start,
        customEnd: lastMonth.end,
      );
      expect(await donutTotal(), 6000);
    });

    test('MoM comparison compares against the previous window', () async {
      select(ReportPeriodPreset.thisMonth);
      await warmComparison();
      final view = await container.read(periodComparisonViewProvider.future);
      expect(view, isNotNull);

      expect(view!.income.currentMinor, 50000);
      expect(view.income.previousMinor, 30000);
      expect(view.income.changeBasisPoints, 6667);

      expect(view.expense.currentMinor, 10000);
      expect(view.expense.previousMinor, 6000);
      expect(view.expense.changeBasisPoints, 6667);

      expect(view.net.currentMinor, 40000);
      expect(view.net.previousMinor, 24000);

      // Per-category: Food rose 150%, Transport is new this month.
      final food = view.categories.singleWhere((c) => c.categoryName == 'Food');
      expect(food.currentMinor, 10000);
      expect(food.previousMinor, 4000);
      expect(food.changeBasisPoints, 15000);
      final transport = view.categories.singleWhere(
        (c) => c.categoryName == 'Transport',
      );
      expect(transport.currentMinor, 0);
      expect(transport.previousMinor, 2000);
      expect(transport.changeBasisPoints, -10000);
    });

    test('YoY comparison uses the same window last year', () async {
      select(ReportPeriodPreset.thisMonth);
      container.read(reportComparisonModeProvider.notifier).state =
          ReportComparisonMode.yearOverYear;
      await warmComparison();
      final view = await container.read(periodComparisonViewProvider.future);
      expect(view, isNotNull);

      final today = dateOnly(DateTime.now());
      expect(view!.comparisonPeriod, samePeriodLastYear(monthlyPeriod(today)));
      // No year-old data: previous is zero, changes undefined.
      expect(view.income.previousMinor, 0);
      expect(view.income.changeBasisPoints, isNull);
      expect(view.expense.deltaMinor, 10000);
    });

    test('all time has no comparison window', () async {
      select(ReportPeriodPreset.allTime);
      expect(container.read(comparisonWindowProvider), isNull);
      expect(await container.read(periodComparisonViewProvider.future), isNull);
    });

    test('daily spend view covers the seeded expense days', () async {
      await container.read(reportCurrenciesProvider.future);
      final view = await container.read(dailySpendViewProvider.future);
      expect(view, isNotNull);
      expect(view!.currencyCode, equals('PHP'));
      // The two seeded expense days (this month + last month) render
      // with their exact totals; other days are zero-filled.
      final byDay = {for (final p in view.points) dateOnly(p.date): p};
      final today = dateOnly(DateTime.now());
      final thisStart = dateOnly(monthlyPeriod(today).start);
      final lastStart = dateOnly(
        previousMonthlyPeriod(monthlyPeriod(today)).start,
      );
      expect(byDay[thisStart]!.spendMinor, equals(10000));
      expect(byDay[lastStart]!.spendMinor, equals(6000));
    });

    test('budget overlay anchors to the budget period', () async {
      await db.budgetsDao.createBudget(
        name: 'Food budget',
        scope: BudgetScope.overall,
        amountMinor: 50000,
        currencyCode: 'PHP',
        periodType: BudgetPeriodType.monthly,
        anchorStartDate: monthlyPeriod(dateOnly(DateTime.now())).start,
      );
      await container.read(reportCurrenciesProvider.future);
      // A raw container cannot await a StreamProvider-backed `.future`
      // (disposed-during-loading); listen instead, which keeps the
      // provider mounted until the drift stream emits.
      final view = await _awaitOverlay(container);
      expect(view, isNotNull);
      expect(view!.budgetName, equals('Food budget'));
      expect(view.currencyCode, equals('PHP'));
      expect(view.budgetLineMinor, equals(50000));
      expect(view.points, isNotEmpty);
    });

    test('budget overlay is null with no active budgets', () async {
      await container.read(reportCurrenciesProvider.future);
      expect(await _awaitOverlay(container), isNull);
    });
  });
}

/// Reads [budgetOverlayViewProvider] via a listener: the provider's
/// dependency chain includes drift `watch` streams, which a raw
/// `ProviderContainer` cannot await through `.future`
/// (disposed-during-loading). The listener keeps it mounted until data
/// arrives.
Future<BudgetOverlayView?> _awaitOverlay(ProviderContainer container) async {
  final completer = Completer<BudgetOverlayView?>();
  final sub = container.listen<AsyncValue<BudgetOverlayView?>>(
    budgetOverlayViewProvider,
    (_, next) {
      next.whenData((view) {
        if (!completer.isCompleted) completer.complete(view);
      });
    },
  );
  try {
    return await completer.future.timeout(const Duration(seconds: 10));
  } finally {
    sub.close();
  }
}
