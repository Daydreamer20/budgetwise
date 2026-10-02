import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/money/number_format_override.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/ai/data/ai_insights_providers.dart';
import 'package:budgetwise/features/ai/data/ai_providers.dart';
import 'package:budgetwise/features/budgets/data/budgets_providers.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:budgetwise/features/reports/domain/net_worth_series.dart';
import 'package:budgetwise/features/reports/domain/report_view_models.dart';
import 'package:budgetwise/features/reports/presentation/daily_spend_chart_card.dart';
import 'package:budgetwise/features/reports/presentation/donut_chart_card.dart';
import 'package:budgetwise/features/reports/presentation/income_expense_bar_card.dart';
import 'package:budgetwise/features/reports/presentation/insights_strip_card.dart';
import 'package:budgetwise/features/reports/presentation/net_worth_chart_card.dart';
import 'package:budgetwise/features/reports/reports_screen.dart';
import 'package:budgetwise/features/security/data/privacy_providers.dart';
import 'package:budgetwise/features/settings/data/app_settings_providers.dart';
import 'package:budgetwise/features/setup/data/setup_providers.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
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

List<CurrencyNetWorthSeries> _netWorth() => [
  CurrencyNetWorthSeries(
    currencyCode: 'PHP',
    points: [
      NetWorthPoint(date: DateTime(2026, 9), netWorthMinor: 10000),
      NetWorthPoint(date: DateTime(2026, 9, 2), netWorthMinor: 12000),
      NetWorthPoint(date: DateTime(2026, 9, 30), netWorthMinor: 15000),
    ],
  ),
];

/// Overrides shared by every screen-level pump: fixture chart data, no
/// comparison/insights/savings content, privacy off, pinned settings.
List<Override> _screenOverrides({List<String> currencies = const ['PHP']}) => [
  reportCurrenciesProvider.overrideWithValue(AsyncValue.data(currencies)),
  donutViewProvider.overrideWithValue(AsyncValue.data(_donut())),
  incomeExpenseBarsViewProvider.overrideWithValue(AsyncValue.data(_bars())),
  dailySpendViewProvider.overrideWithValue(AsyncValue.data(_dailySpend())),
  budgetOverlayViewProvider.overrideWithValue(
    const AsyncValue<BudgetOverlayView?>.data(null),
  ),
  netWorthTrendViewProvider.overrideWithValue(AsyncValue.data(_netWorth())),
  insightsViewProvider.overrideWithValue(const AsyncValue.data(null)),
  // The AI insights card reads its flag + view model from providers;
  // pin them so the tests never touch the real database.
  insightsV2EnabledProvider.overrideWithValue(const AsyncValue.data(true)),
  aiInsightsViewProvider.overrideWithValue(
    const AsyncValue<AiInsightsView?>.data(null),
  ),
  savingsRateViewProvider.overrideWithValue(const AsyncValue.data(null)),
  periodComparisonViewProvider.overrideWithValue(const AsyncValue.data(null)),
  activeBudgetsProvider.overrideWithValue(const AsyncValue.data([])),
  privacyModeProvider.overrideWithValue(const AsyncValue.data(false)),
  colorBlindSafeChartsProvider.overrideWithValue(const AsyncValue.data(false)),
  monthStartDayProvider.overrideWithValue(const AsyncValue.data(1)),
  numberFormatOptionProvider.overrideWithValue(
    const AsyncValue.data(NumberFormatOption.followLocale),
  ),
];

/// Pumps [ReportsScreen] at [surface] with the fixture overrides.
Future<void> _pumpReports(
  WidgetTester tester, {
  required Size surface,
  List<String> currencies = const ['PHP'],
  ProviderContainer? container,
}) async {
  tester.view.physicalSize = surface;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final scope = container == null
      ? ProviderScope(
          overrides: _screenOverrides(currencies: currencies),
          child: const _ReportsApp(),
        )
      : UncontrolledProviderScope(
          container: container,
          child: const _ReportsApp(),
        );
  await tester.pumpWidget(scope);
  await tester.pumpAndSettle();
}

class _ReportsApp extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: ReportsScreen()),
    );
  }
}

/// Pumps a single chart [card] at [surface] with the fixture data it
/// reads.
Future<void> _pumpCard(
  WidgetTester tester,
  Widget card, {
  required Size surface,
}) async {
  tester.view.physicalSize = surface;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        donutViewProvider.overrideWithValue(AsyncValue.data(_donut())),
        incomeExpenseBarsViewProvider.overrideWithValue(
          AsyncValue.data(_bars()),
        ),
        dailySpendViewProvider.overrideWithValue(
          AsyncValue.data(_dailySpend()),
        ),
        budgetOverlayViewProvider.overrideWithValue(
          const AsyncValue<BudgetOverlayView?>.data(null),
        ),
        netWorthTrendViewProvider.overrideWithValue(
          AsyncValue.data(_netWorth()),
        ),
        privacyModeProvider.overrideWithValue(const AsyncValue.data(false)),
        colorBlindSafeChartsProvider.overrideWithValue(
          const AsyncValue.data(false),
        ),
        numberFormatOptionProvider.overrideWithValue(
          const AsyncValue.data(NumberFormatOption.followLocale),
        ),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: SingleChildScrollView(child: card)),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('ReportsScreen responsive layout', () {
    testWidgets('wide: the five chart cards flow into two columns', (
      tester,
    ) async {
      await _pumpReports(tester, surface: const Size(1280, 800));
      final donutCenter = tester.getCenter(find.byType(DonutChartCard));
      final barsCenter = tester.getCenter(find.byType(IncomeExpenseBarCard));
      // The donut heads the left column, the bars the right column.
      expect(donutCenter.dx, lessThan(barsCenter.dx));
      expect(
        (donutCenter.dy - barsCenter.dy).abs(),
        lessThan(400),
        reason: 'both cards head their column at roughly the same height',
      );
      // The info cards still span the full width above the columns.
      final insightsCenter = tester.getCenter(
        find.byType(InsightsStripCard, skipOffstage: false),
      );
      expect(insightsCenter.dx, closeTo(640, 1));
    });

    testWidgets('narrow: the chart cards stack full-width in one column', (
      tester,
    ) async {
      await _pumpReports(tester, surface: const Size(390, 844));
      // The screen is a lazy ListView: scroll each card into view, then
      // assert it spans the full width (both centered on 195dp).
      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.byType(DonutChartCard),
        200,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      expect(tester.getCenter(find.byType(DonutChartCard)).dx, closeTo(195, 1));
      await tester.scrollUntilVisible(
        find.byType(IncomeExpenseBarCard),
        200,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      expect(
        tester.getCenter(find.byType(IncomeExpenseBarCard)).dx,
        closeTo(195, 1),
      );
    });

    testWidgets('rotating the device keeps the currency selection', (
      tester,
    ) async {
      final container = ProviderContainer(
        overrides: _screenOverrides(currencies: const ['PHP', 'USD']),
      );
      addTearDown(container.dispose);
      await _pumpReports(
        tester,
        surface: const Size(390, 844),
        currencies: const ['PHP', 'USD'],
        container: container,
      );
      await tester.tap(find.text('USD'));
      await tester.pumpAndSettle();
      expect(container.read(reportCurrencySelectionProvider), 'USD');
      // Rotate to landscape: the layout rebuilds (two columns now) but
      // the provider-held selection survives.
      tester.view.physicalSize = const Size(844, 390);
      await tester.pumpAndSettle();
      expect(container.read(reportCurrencySelectionProvider), 'USD');
      expect(
        tester.getCenter(find.byType(DonutChartCard)).dx,
        lessThan(tester.getCenter(find.byType(IncomeExpenseBarCard)).dx),
      );
    });
  });

  group('landscape charts', () {
    testWidgets('donut is taller with the legend beside the pie', (
      tester,
    ) async {
      await _pumpCard(
        tester,
        const DonutChartCard(),
        surface: const Size(800, 500),
      );
      expect(tester.getSize(find.byType(PieChart)).height, 260);
      final pieCenter = tester.getCenter(find.byType(PieChart));
      // 'Food' is a legend-row label (pie percents are painted text).
      final legendCenter = tester.getCenter(find.text('Food'));
      expect(legendCenter.dx, greaterThan(pieCenter.dx));
    });

    testWidgets('donut stacks the legend below the pie in portrait', (
      tester,
    ) async {
      await _pumpCard(
        tester,
        const DonutChartCard(),
        surface: const Size(390, 844),
      );
      expect(tester.getSize(find.byType(PieChart)).height, 220);
      final pieCenter = tester.getCenter(find.byType(PieChart));
      final legendCenter = tester.getCenter(find.text('Food'));
      expect(legendCenter.dy, greaterThan(pieCenter.dy));
    });

    testWidgets('bar and line charts grow taller in landscape', (tester) async {
      await _pumpCard(
        tester,
        const IncomeExpenseBarCard(),
        surface: const Size(800, 500),
      );
      expect(tester.getSize(find.byType(BarChart)).height, 260);

      await _pumpCard(
        tester,
        const DailySpendChartCard(),
        surface: const Size(800, 500),
      );
      expect(tester.getSize(find.byType(LineChart)).height, 260);
    });

    testWidgets('bar and line charts keep portrait height', (tester) async {
      await _pumpCard(
        tester,
        const IncomeExpenseBarCard(),
        surface: const Size(390, 844),
      );
      expect(tester.getSize(find.byType(BarChart)).height, 220);

      await _pumpCard(
        tester,
        const NetWorthChartCard(),
        surface: const Size(390, 844),
      );
      expect(tester.getSize(find.byType(LineChart)).height, 220);
    });
  });
}
