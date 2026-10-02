import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/ai/data/ai_insights_providers.dart';
import 'package:budgetwise/features/ai/data/ai_providers.dart';
import 'package:budgetwise/features/budgets/data/budgets_providers.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:budgetwise/features/reports/domain/insights.dart';
import 'package:budgetwise/features/reports/domain/net_worth_series.dart';
import 'package:budgetwise/features/reports/domain/period_comparison.dart';
import 'package:budgetwise/features/reports/domain/report_periods.dart';
import 'package:budgetwise/features/reports/domain/report_view_models.dart';
import 'package:budgetwise/features/reports/reports_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

final _month = DatePeriod(start: DateTime(2026, 9), end: DateTime(2026, 10));

DonutView _donut() => buildDonutView([
  const CategoryTotal(
    categoryId: 'c1',
    categoryName: 'Food',
    currencyCode: 'PHP',
    totalMinor: 6000,
    count: 2,
  ),
  const CategoryTotal(
    categoryId: null,
    categoryName: null,
    currencyCode: 'PHP',
    totalMinor: 4000,
    count: 1,
  ),
], currencyCode: 'PHP');

IncomeExpenseBarsView _bars() => buildIncomeExpenseBars(
  incomeByDay: [
    DayTotal(
      day: DateTime(2026, 9, 5),
      currencyCode: 'PHP',
      totalMinor: 10000,
      count: 1,
    ),
  ],
  expenseByDay: [
    DayTotal(
      day: DateTime(2026, 9, 6),
      currencyCode: 'PHP',
      totalMinor: 7000,
      count: 2,
    ),
  ],
  months: [_month],
  currencyCode: 'PHP',
);

DailySpendView _dailySpend() => buildDailySpendView(
  expenseByDay: [
    DayTotal(
      day: DateTime(2026, 9, 6),
      currencyCode: 'PHP',
      totalMinor: 7000,
      count: 2,
    ),
  ],
  period: _month,
  currencyCode: 'PHP',
);

List<CurrencyNetWorthSeries> _netWorth() => [
  CurrencyNetWorthSeries(
    currencyCode: 'PHP',
    points: [
      NetWorthPoint(date: DateTime(2026, 9), netWorthMinor: 10000),
      NetWorthPoint(date: DateTime(2026, 9, 2), netWorthMinor: 12000),
    ],
  ),
];

InsightsView _insights() => buildInsightsView(
  expenseByCategory: const [
    CategoryTotal(
      categoryId: 'c1',
      categoryName: 'Food',
      currencyCode: 'PHP',
      totalMinor: 6000,
      count: 2,
    ),
  ],
  expenseByDay: [
    DayTotal(
      day: DateTime(2026, 9, 6),
      currencyCode: 'PHP',
      totalMinor: 6000,
      count: 2,
    ),
  ],
  biggestExpense: LargestTransaction(
    transactionId: 't-1',
    amountMinor: 4000,
    currencyCode: 'PHP',
    occurredAt: DateTime(2026, 9, 6),
    payee: 'Jollibee',
    categoryId: 'c1',
    categoryName: 'Food',
  ),
  period: _month,
  currencyCode: 'PHP',
);

/// A MoM comparison fixture: Sep 2026 vs Aug 2026, income 50k/30k,
/// expenses 10k/6k, Food +150%, Transport disappeared, New appeared.
PeriodComparisonView _comparison() {
  final current = DatePeriod(
    start: DateTime(2026, 9),
    end: DateTime(2026, 9, 30),
  );
  final previous = DatePeriod(
    start: DateTime(2026, 8),
    end: DateTime(2026, 8, 31),
  );
  TypeTotal type(TransactionType t, int total) =>
      TypeTotal(type: t, currencyCode: 'PHP', totalMinor: total, count: 1);
  CategoryTotal category(String id, String name, int total) => CategoryTotal(
    categoryId: id,
    categoryName: name,
    currencyCode: 'PHP',
    totalMinor: total,
    count: 1,
  );
  return buildPeriodComparison(
    currencyCode: 'PHP',
    currentPeriod: current,
    comparisonPeriod: previous,
    mode: ReportComparisonMode.monthOverMonth,
    currentByType: [
      type(TransactionType.income, 50000),
      type(TransactionType.expense, 10000),
    ],
    previousByType: [
      type(TransactionType.income, 30000),
      type(TransactionType.expense, 6000),
    ],
    currentByCategory: [
      category('dining', 'Dining', 10000),
      category('new', 'New', 3000),
    ],
    previousByCategory: [
      category('dining', 'Dining', 4000),
      category('rides', 'Rides', 2000),
    ],
  );
}

/// Seeds one expense in the current month-start-day month and one in the
/// previous month, so the real comparison provider has data to compare.
Future<AppDatabase> _seedComparisonDb() async {
  final db = openTestDatabase();
  final accountId = await db.accountsDao.createAccount(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'PHP',
  );
  final food = await db.categoriesDao.createCategory(
    name: 'Food',
    kind: CategoryKind.expense,
  );
  final today = dateOnly(DateTime.now());
  final thisMonth = monthlyPeriod(today);
  final lastMonth = previousMonthlyPeriod(thisMonth);
  Future<void> tx(int amountMinor, DateTime occurredAt) =>
      db.transactionsDao.createTransaction(
        type: TransactionType.expense,
        amountMinor: amountMinor,
        currencyCode: 'PHP',
        accountId: accountId,
        categoryId: food,
        occurredAt: occurredAt,
      );
  await tx(10000, thisMonth.start);
  await tx(6000, lastMonth.start);
  return db;
}

/// Pumps [ReportsScreen] with chart providers overridden by fixtures and
/// returns the container so tests can assert provider state after
/// interacting with the period picker.
///
/// When [realComparison] is true, the comparison card uses the real
/// [periodComparisonViewProvider] against a seeded in-memory database
/// instead of a fixture, so period changes re-run the real query.
Future<ProviderContainer> _pumpReports(
  WidgetTester tester, {
  PeriodComparisonView? comparisonView,
  bool realComparison = false,
  InsightsView? insights,
}) async {
  AppDatabase? db;
  final overrides = [
    reportsMonthStartDayProvider.overrideWithValue(1),
    reportCurrenciesProvider.overrideWithValue(const AsyncValue.data(['PHP'])),
    donutViewProvider.overrideWithValue(AsyncValue.data(_donut())),
    incomeExpenseBarsViewProvider.overrideWithValue(AsyncValue.data(_bars())),
    dailySpendViewProvider.overrideWithValue(AsyncValue.data(_dailySpend())),
    budgetOverlayViewProvider.overrideWithValue(
      const AsyncValue<BudgetOverlayView?>.data(null),
    ),
    netWorthTrendViewProvider.overrideWithValue(AsyncValue.data(_netWorth())),
    insightsViewProvider.overrideWithValue(
      AsyncValue.data(insights ?? _insights()),
    ),
    // The AI insights card reads its flag + view model from providers;
    // pin them so the tests never touch the real database.
    insightsV2EnabledProvider.overrideWithValue(const AsyncValue.data(true)),
    aiInsightsViewProvider.overrideWithValue(
      const AsyncValue<AiInsightsView?>.data(null),
    ),
    activeBudgetsProvider.overrideWithValue(const AsyncValue.data([])),
  ];
  if (realComparison) {
    db = await _seedComparisonDb();
    addTearDown(db.close);
    overrides.add(appDatabaseProvider.overrideWithValue(db));
  } else {
    overrides.add(
      periodComparisonViewProvider.overrideWithValue(
        AsyncValue.data(comparisonView),
      ),
    );
  }
  final container = ProviderContainer(overrides: overrides);
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: ReportsScreen()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  group('ReportPeriodPicker', () {
    testWidgets('selecting a preset updates the selection and window', (
      tester,
    ) async {
      final container = await _pumpReports(tester);

      expect(
        container.read(reportPeriodSelectionProvider).preset,
        ReportPeriodPreset.last6Months,
      );
      expect(
        tester
            .widget<ChoiceChip>(
              find.byKey(const Key('reportPeriodChip-last6Months')),
            )
            .selected,
        isTrue,
      );

      await tester.tap(find.byKey(const Key('reportPeriodChip-lastMonth')));
      await tester.pumpAndSettle();

      expect(
        container.read(reportPeriodSelectionProvider).preset,
        ReportPeriodPreset.lastMonth,
      );
      final today = dateOnly(DateTime.now());
      final lastMonth = previousMonthlyPeriod(monthlyPeriod(today));
      expect(container.read(reportWindowProvider), lastMonth);
      expect(
        tester.widget<Text>(find.byKey(const Key('reportPeriodRange'))).data,
        contains('2026'),
      );
    });

    testWidgets('custom preset reveals date pickers and clamps the range', (
      tester,
    ) async {
      final container = await _pumpReports(tester);

      await tester.ensureVisible(
        find.byKey(const Key('reportPeriodChip-custom')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('reportPeriodChip-custom')));
      await tester.pumpAndSettle();

      expect(
        container.read(reportPeriodSelectionProvider).preset,
        ReportPeriodPreset.custom,
      );
      expect(find.byKey(const Key('reportPeriodCustomStart')), findsOneWidget);
      expect(find.byKey(const Key('reportPeriodCustomEnd')), findsOneWidget);

      // Pick a start day; the range starts at month start with the end on
      // today, so picking day 20 exercises the end clamp when today is
      // before the 20th.
      await tester.tap(find.byKey(const Key('reportPeriodCustomStart')));
      await tester.pumpAndSettle();
      expect(find.byType(CalendarDatePicker), findsOneWidget);
      await tester.tap(find.text('20'));
      await tester.pump();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      final today = dateOnly(DateTime.now());
      final picked = DateTime(today.year, today.month, 20);
      final selection = container.read(reportPeriodSelectionProvider);
      if (picked.isAfter(today)) {
        // The end was today: choosing a later start pushes the end out.
        expect(selection.customStart, today);
        expect(selection.customEnd, picked);
      } else {
        expect(selection.customStart, picked);
        expect(selection.customEnd, today);
      }
    });
  });

  group('PeriodComparisonCard', () {
    testWidgets('renders totals, deltas, percents, and category rows', (
      tester,
    ) async {
      // The comparison card sits near the top of the screen, so its rows
      // are findable without scrolling.
      await _pumpReports(tester, comparisonView: _comparison());

      // Totals.
      expect(find.text('Income'), findsOneWidget);
      expect(find.text('Expenses'), findsOneWidget);
      expect(find.text('Net'), findsOneWidget);
      expect(find.text('+66.6%'), findsNWidgets(3));
      expect(find.text('+₱200.00'), findsOneWidget);

      // Category rows.
      expect(find.text('Dining'), findsOneWidget);
      expect(find.text('+150.0%'), findsOneWidget);
      expect(find.text('Rides'), findsOneWidget);
      expect(find.text('-100.0%'), findsOneWidget);
      expect(find.text('New'), findsOneWidget);
      // Undefined change (new category) renders the placeholder.
      expect(find.text('—'), findsOneWidget);
    });

    testWidgets('mode toggle switches MoM to YoY', (tester) async {
      final container = await _pumpReports(
        tester,
        comparisonView: _comparison(),
      );

      expect(
        container.read(reportComparisonModeProvider),
        ReportComparisonMode.monthOverMonth,
      );

      await tester.tap(find.text('YoY'));
      await tester.pumpAndSettle();

      expect(
        container.read(reportComparisonModeProvider),
        ReportComparisonMode.yearOverYear,
      );
      // The subtitle names the comparison window.
      final subtitle = tester
          .widget<Text>(find.byKey(const Key('compareVsPeriod')))
          .data!;
      expect(subtitle, contains('2026'));
    });

    testWidgets('all time hides the comparison card', (tester) async {
      // Uses the real comparison provider against a seeded in-memory
      // database, so selecting all time re-runs the real query path.
      await _pumpReports(tester, realComparison: true);
      expect(find.text('Period comparison'), findsOneWidget);

      // The preset chips sit at the top of the screen; select all time
      // before any scrolling.
      await tester.ensureVisible(
        find.byKey(const Key('reportPeriodChip-allTime')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('reportPeriodChip-allTime')));
      await tester.pumpAndSettle();

      expect(find.text('Period comparison'), findsNothing);
    });

    testWidgets('no comparison data hides the card', (tester) async {
      await _pumpReports(tester);
      expect(find.text('Period comparison'), findsNothing);
    });
  });
}
