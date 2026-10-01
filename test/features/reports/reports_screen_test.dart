import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/budgets/data/budgets_providers.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:budgetwise/features/reports/domain/net_worth_series.dart';
import 'package:budgetwise/features/reports/domain/report_view_models.dart';
import 'package:budgetwise/features/reports/reports_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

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
  // When true, the budget overlay provider yields null (no budgets exist),
  // so the card shows the create-a-budget prompt.
  bool noBudgetOverlay = false,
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
        activeBudgetsProvider.overrideWithValue(const AsyncValue.data([])),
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
  });
}
