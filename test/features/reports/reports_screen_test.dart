import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/ai/data/ai_insights_providers.dart';
import 'package:budgetwise/features/ai/data/ai_providers.dart';
import 'package:budgetwise/features/budgets/data/budgets_providers.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:budgetwise/features/reports/domain/insights.dart';
import 'package:budgetwise/features/reports/domain/net_worth_series.dart';
import 'package:budgetwise/features/reports/domain/report_view_models.dart';
import 'package:budgetwise/features/reports/domain/savings_rate.dart';
import 'package:budgetwise/features/reports/reports_screen.dart';
import 'package:budgetwise/features/security/data/privacy_providers.dart';
import 'package:budgetwise/features/settings/data/app_settings_providers.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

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

BudgetOverlayView _overlay() => buildBudgetOverlay(
  budgetId: 'b-1',
  budgetName: 'Food',
  currencyCode: 'PHP',
  period: _month,
  budgetEffectiveMinor: 8000,
  expenseByDay: [
    DayTotal(
      day: DateTime(2026, 9, 6),
      currencyCode: 'PHP',
      totalMinor: 7000,
      count: 2,
    ),
  ],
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

/// The insights fixture: 10000 USD spend over September 2026 (30 days),
/// so the average is 333 minor ($3.33); the biggest expense is the
/// 5000 'Jollibee' row.
InsightsView _insights() => buildInsightsView(
  expenseByCategory: [
    const CategoryTotal(
      categoryId: 'c1',
      categoryName: 'Food',
      currencyCode: 'USD',
      totalMinor: 6000,
      count: 2,
    ),
    const CategoryTotal(
      categoryId: 'c2',
      categoryName: 'Transport',
      currencyCode: 'USD',
      totalMinor: 4000,
      count: 1,
    ),
  ],
  expenseByDay: [
    DayTotal(
      day: DateTime(2026, 9, 5),
      currencyCode: 'USD',
      totalMinor: 2000,
      count: 1,
    ),
    DayTotal(
      day: DateTime(2026, 9, 6),
      currencyCode: 'USD',
      totalMinor: 8000,
      count: 2,
    ),
  ],
  biggestExpense: LargestTransaction(
    transactionId: 't-1',
    amountMinor: 5000,
    currencyCode: 'USD',
    occurredAt: DateTime(2026, 9, 6),
    payee: 'Jollibee',
    categoryId: 'c1',
    categoryName: 'Food',
  ),
  period: customPeriod(DateTime(2026, 9), DateTime(2026, 9, 30)),
  currencyCode: 'USD',
);

InsightsView _emptyInsights() => buildInsightsView(
  expenseByCategory: const [],
  expenseByDay: const [],
  biggestExpense: null,
  period: customPeriod(DateTime(2026, 9), DateTime(2026, 9, 30)),
  currencyCode: 'USD',
);

/// Empty AI insights view: no observed baseline months, so the card shows
/// the not-enough-history line instead of the generic empty state.
AiInsightsView _emptyAiInsights() => AiInsightsView(
  period: monthlyPeriod(DateTime(2026, 9, 15)),
  currencyCode: 'PHP',
  anomalies: const [],
  summary: null,
  baselineMonthCount: 0,
);

/// Pumps [ReportsScreen] with the chart providers overridden by fixtures.
///
/// [currencies] controls the currency selector segments; the remaining
/// arguments replace individual chart fixtures (null = default fixture).
Future<void> _pumpReports(
  WidgetTester tester, {
  List<String> currencies = const ['PHP'],
  DonutView? donut,
  IncomeExpenseBarsView? bars,
  DailySpendView? dailySpend,
  BudgetOverlayView? overlay,
  List<CurrencyNetWorthSeries>? netWorth,
  InsightsView? insights,
  // When true, the budget overlay provider yields null (no budgets exist),
  // so the card shows the create-a-budget prompt.
  bool noBudgetOverlay = false,
  // The savings-rate card derives its view from the bars fixture when not
  // overridden, so the two cards always agree in tests.
  SavingsRateView? savingsRate,
  // MoneyText masks every amount when true; defaults to false so fixtures
  // assert real figures unless the test is about privacy.
  bool privacyMode = false,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        reportCurrenciesProvider.overrideWithValue(AsyncValue.data(currencies)),
        donutViewProvider.overrideWithValue(AsyncValue.data(donut ?? _donut())),
        incomeExpenseBarsViewProvider.overrideWithValue(
          AsyncValue.data(bars ?? _bars()),
        ),
        dailySpendViewProvider.overrideWithValue(
          AsyncValue.data(dailySpend ?? _dailySpend()),
        ),
        budgetOverlayViewProvider.overrideWithValue(
          AsyncValue<BudgetOverlayView?>.data(
            noBudgetOverlay ? null : (overlay ?? _overlay()),
          ),
        ),
        netWorthTrendViewProvider.overrideWithValue(
          AsyncValue.data(netWorth ?? _netWorth()),
        ),
        insightsViewProvider.overrideWithValue(
          AsyncValue.data(insights ?? _insights()),
        ),
        // Pin the AI insights flag + view model so the card never touches
        // the real database.
        insightsV2EnabledProvider.overrideWithValue(
          const AsyncValue.data(true),
        ),
        aiInsightsViewProvider.overrideWithValue(
          AsyncValue.data(_emptyAiInsights()),
        ),
        savingsRateViewProvider.overrideWithValue(
          AsyncValue.data(
            savingsRate ??
                buildSavingsRateView(
                  buckets: (bars ?? _bars()).buckets,
                  currencyCode: 'PHP',
                ),
          ),
        ),
        activeBudgetsProvider.overrideWithValue(const AsyncValue.data([])),
        privacyModeProvider.overrideWithValue(AsyncValue.data(privacyMode)),
        // Pin the color-blind toggle so chart cards never touch the real DB.
        colorBlindSafeChartsProvider.overrideWithValue(
          const AsyncValue.data(false),
        ),
      ],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: ReportsScreen()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Scrolls the card titled [title] into view (the screen is a lazy
/// [ListView], so offscreen cards are not built until dragged into the
/// cache extent).
Future<void> _scrollToCard(WidgetTester tester, String title) async {
  final scrollable = find.byType(Scrollable).first;
  for (var i = 0; i < 10; i++) {
    if (find.text(title, skipOffstage: false).evaluate().isNotEmpty) break;
    await tester.drag(scrollable, const Offset(0, -600));
    await tester.pumpAndSettle();
  }
  await tester.scrollUntilVisible(
    find.text(title, skipOffstage: false),
    100,
    scrollable: scrollable,
  );
  await tester.pumpAndSettle();
}

void main() {
  group('ReportsScreen', () {
    testWidgets('renders all five charts with fixture data', (tester) async {
      await _pumpReports(tester);

      // Each card exists with its title and draws its chart once
      // scrolled into view.
      await _scrollToCard(tester, 'Spending by category');
      expect(find.byType(PieChart), findsOneWidget);

      await _scrollToCard(tester, 'Income vs expenses');
      expect(find.byType(BarChart), findsOneWidget);

      for (final title in ['Daily spending', 'Budget vs actual', 'Net worth']) {
        await _scrollToCard(tester, title);
        // Neighboring cards can share the viewport, so there may be more
        // than one line chart onstage; the point is this card drew its own.
        expect(find.byType(LineChart), findsWidgets);
      }
    });

    testWidgets('donut legend shows category names', (tester) async {
      await _pumpReports(tester);
      await _scrollToCard(tester, 'Spending by category');

      expect(find.text('Food'), findsOneWidget);
      // Null category names are localized as "Uncategorized".
      expect(find.text('Uncategorized'), findsOneWidget);
    });

    testWidgets('currency selector switches the active currency', (
      tester,
    ) async {
      await _pumpReports(tester, currencies: ['PHP', 'USD']);

      await tester.tap(find.text('USD'));
      await tester.pumpAndSettle();

      final segments = tester.widget<SegmentedButton<String>>(
        find.byType(SegmentedButton<String>),
      );
      expect(segments.selected, {'USD'});
    });

    testWidgets('empty views show the empty state instead of charts', (
      tester,
    ) async {
      await _pumpReports(
        tester,
        donut: buildDonutView(const [], currencyCode: 'PHP'),
        bars: buildIncomeExpenseBars(
          incomeByDay: const [],
          expenseByDay: const [],
          months: [_month],
          currencyCode: 'PHP',
        ),
        dailySpend: buildDailySpendView(
          expenseByDay: const [],
          period: _month,
          currencyCode: 'PHP',
        ),
        netWorth: const [],
      );

      expect(find.byType(PieChart, skipOffstage: false), findsNothing);
      expect(find.byType(BarChart, skipOffstage: false), findsNothing);
      // Donut, bars, daily spend, and net worth are empty; the budget
      // overlay keeps its fixture data. Each empty card shows the empty
      // state once scrolled into view.
      for (final title in [
        'Spending by category',
        'Income vs expenses',
        'Daily spending',
        'Net worth',
      ]) {
        await _scrollToCard(tester, title);
        // Neighboring empty cards can share the viewport.
        expect(find.text('No data for this period yet.'), findsWidgets);
      }

      await _scrollToCard(tester, 'Budget vs actual');
      expect(find.byType(LineChart), findsWidgets);
    });

    testWidgets('budget card prompts to create a budget when none exist', (
      tester,
    ) async {
      await _pumpReports(tester, noBudgetOverlay: true);
      await _scrollToCard(tester, 'Budget vs actual');

      expect(
        find.text('Create a budget to see spend against it.'),
        findsOneWidget,
      );
    });

    testWidgets('insights strip renders the four tiles with fixture data', (
      tester,
    ) async {
      await _pumpReports(tester);
      await _scrollToCard(tester, 'Insights');

      // Tile labels.
      for (final label in [
        'Avg daily spend',
        'Biggest expense',
        'Top category',
        'Busiest day',
      ]) {
        expect(find.text(label, skipOffstage: false), findsOneWidget);
      }

      // Tile values, scoped to each tile so overlapping amounts in the
      // chart cards can't collide.
      final avg = find.byKey(const Key('insightTile-avgDaily'));
      expect(avg, findsOneWidget);
      expect(
        find.descendant(of: avg, matching: find.text(r'$3.33')),
        findsOneWidget,
      );

      final biggest = find.byKey(const Key('insightTile-biggest'));
      expect(biggest, findsOneWidget);
      expect(
        find.descendant(of: biggest, matching: find.text(r'$50.00')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: biggest, matching: find.text('Jollibee')),
        findsOneWidget,
      );

      final top = find.byKey(const Key('insightTile-topCategory'));
      expect(top, findsOneWidget);
      expect(
        find.descendant(of: top, matching: find.text('Food')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: top, matching: find.text(r'$60.00')),
        findsOneWidget,
      );

      final busy = find.byKey(const Key('insightTile-busiestDay'));
      expect(busy, findsOneWidget);
      final busyDate = DateFormat.yMMMd('en').format(DateTime(2026, 9, 6));
      expect(
        find.descendant(of: busy, matching: find.text(busyDate)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: busy, matching: find.text(r'$80.00')),
        findsOneWidget,
      );
    });

    testWidgets('insights strip shows the empty state when there is no spend', (
      tester,
    ) async {
      await _pumpReports(tester, insights: _emptyInsights());
      await _scrollToCard(tester, 'Insights');

      expect(
        find.byKey(const Key('insightTile-avgDaily'), skipOffstage: false),
        findsNothing,
      );
      expect(find.text('No data for this period yet.'), findsOneWidget);
    });

    testWidgets('privacy mode masks every chart amount', (tester) async {
      await _pumpReports(tester, privacyMode: true);

      // Donut legend, comparison table, insights and axis labels all mask.
      expect(find.text('•••'), findsWidgets);
      // The donut total and legend amounts leak nothing.
      expect(find.text('₱100.00'), findsNothing);
      expect(find.text('₱60.00'), findsNothing);
    });
  });
}
