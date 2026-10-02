import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:budgetwise/features/reports/domain/chart_palettes.dart';
import 'package:budgetwise/features/reports/domain/net_worth_series.dart';
import 'package:budgetwise/features/reports/domain/report_view_models.dart';
import 'package:budgetwise/features/reports/presentation/budget_overlay_card.dart';
import 'package:budgetwise/features/reports/presentation/daily_spend_chart_card.dart';
import 'package:budgetwise/features/reports/presentation/donut_chart_card.dart';
import 'package:budgetwise/features/reports/presentation/income_expense_bar_card.dart';
import 'package:budgetwise/features/reports/presentation/net_worth_chart_card.dart';
import 'package:budgetwise/features/reports/presentation/report_card.dart';
import 'package:budgetwise/features/security/data/privacy_providers.dart';
import 'package:budgetwise/features/settings/data/app_settings_providers.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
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
      day: DateTime(2026, 9, 5),
      currencyCode: 'PHP',
      totalMinor: 10000,
      count: 1,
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

/// Pumps one chart card with the color-blind-safe toggle forced on or off.
///
/// The privacy toggle is pinned off so the real figures render.
Future<void> _pumpCard(
  WidgetTester tester,
  Widget card, {
  required bool colorBlindSafe,
  List<Override> overrides = const [],
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        colorBlindSafeChartsProvider.overrideWithValue(
          AsyncValue.data(colorBlindSafe),
        ),
        privacyModeProvider.overrideWithValue(const AsyncValue.data(false)),
        ...overrides,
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

/// The swatch color of the legend row labeled [label], or null when the
/// row (or its swatch) is missing.
Color? _legendSwatchColor(WidgetTester tester, String label) {
  final row = find.ancestor(
    of: find.text(label),
    matching: find.byType(LegendRow),
  );
  expect(row, findsOneWidget);
  final containers = find.descendant(of: row, matching: find.byType(Container));
  for (final container in tester.widgetList<Container>(containers)) {
    final decoration = container.decoration;
    if (decoration is BoxDecoration && decoration.color != null) {
      return decoration.color;
    }
  }
  return null;
}

void main() {
  group('color-blind-safe chart palette wiring', () {
    testWidgets('donut slices use the Okabe-Ito palette when enabled', (
      tester,
    ) async {
      await _pumpCard(
        tester,
        const DonutChartCard(),
        colorBlindSafe: true,
        overrides: [
          donutViewProvider.overrideWithValue(AsyncValue.data(_donut())),
        ],
      );
      expect(_legendSwatchColor(tester, 'Food'), const Color(0xFFE69F00));
      expect(
        _legendSwatchColor(tester, 'Uncategorized'),
        const Color(0xFF56B4E9),
      );
    });

    testWidgets('donut slices stay theme-derived when disabled', (
      tester,
    ) async {
      await _pumpCard(
        tester,
        const DonutChartCard(),
        colorBlindSafe: false,
        overrides: [
          donutViewProvider.overrideWithValue(AsyncValue.data(_donut())),
        ],
      );
      final swatch = _legendSwatchColor(tester, 'Food');
      expect(swatch, isNotNull);
      expect(swatch, isNot(colorBlindSafeIncomeColor));
      expect(swatch!.toARGB32(), isNot(0xFFE69F00));
    });

    testWidgets('income/expense bars use the safe pair when enabled', (
      tester,
    ) async {
      await _pumpCard(
        tester,
        const IncomeExpenseBarCard(),
        colorBlindSafe: true,
        overrides: [
          incomeExpenseBarsViewProvider.overrideWithValue(
            AsyncValue.data(_bars()),
          ),
        ],
      );
      expect(_legendSwatchColor(tester, 'Income'), colorBlindSafeIncomeColor);
      expect(
        _legendSwatchColor(tester, 'Expenses'),
        colorBlindSafeExpenseColor,
      );
    });

    testWidgets('daily-spend line uses the safe expense color when enabled', (
      tester,
    ) async {
      await _pumpCard(
        tester,
        const DailySpendChartCard(),
        colorBlindSafe: true,
        overrides: [
          dailySpendViewProvider.overrideWithValue(
            AsyncValue.data(_dailySpend()),
          ),
        ],
      );
      expect(_legendSwatchColor(tester, 'Total'), colorBlindSafeExpenseColor);
    });

    testWidgets('budget overlay uses safe spend/budget colors when enabled', (
      tester,
    ) async {
      await _pumpCard(
        tester,
        const BudgetOverlayCard(),
        colorBlindSafe: true,
        overrides: [
          budgetOverlayViewProvider.overrideWithValue(
            AsyncValue.data(_overlay()),
          ),
        ],
      );
      expect(_legendSwatchColor(tester, 'Spent'), colorBlindSafeExpenseColor);
      expect(
        _legendSwatchColor(tester, 'Budget'),
        colorBlindSafeBudgetLineColor,
      );
    });

    testWidgets('net-worth line uses the safe income color when enabled', (
      tester,
    ) async {
      await _pumpCard(
        tester,
        const NetWorthChartCard(),
        colorBlindSafe: true,
        overrides: [
          netWorthTrendViewProvider.overrideWithValue(
            AsyncValue.data(_netWorth()),
          ),
        ],
      );
      final swatch = _legendSwatchColor(tester, 'Current');
      expect(swatch, colorBlindSafeIncomeColor);
    });
  });

  group('chart semantics labels', () {
    testWidgets('donut chart announces a labeled summary region', (
      tester,
    ) async {
      await _pumpCard(
        tester,
        const DonutChartCard(),
        colorBlindSafe: false,
        overrides: [
          donutViewProvider.overrideWithValue(AsyncValue.data(_donut())),
        ],
      );
      expect(
        find.bySemanticsLabel(RegExp('Spending by category chart')),
        findsOneWidget,
      );
    });

    testWidgets('bar chart announces a labeled summary region', (tester) async {
      await _pumpCard(
        tester,
        const IncomeExpenseBarCard(),
        colorBlindSafe: false,
        overrides: [
          incomeExpenseBarsViewProvider.overrideWithValue(
            AsyncValue.data(_bars()),
          ),
        ],
      );
      expect(
        find.bySemanticsLabel(RegExp('Income versus expenses chart')),
        findsOneWidget,
      );
    });

    testWidgets('daily-spend chart announces a labeled summary region', (
      tester,
    ) async {
      await _pumpCard(
        tester,
        const DailySpendChartCard(),
        colorBlindSafe: false,
        overrides: [
          dailySpendViewProvider.overrideWithValue(
            AsyncValue.data(_dailySpend()),
          ),
        ],
      );
      expect(
        find.bySemanticsLabel(RegExp('Daily spending chart')),
        findsOneWidget,
      );
    });

    testWidgets('budget overlay announces a labeled summary region', (
      tester,
    ) async {
      await _pumpCard(
        tester,
        const BudgetOverlayCard(),
        colorBlindSafe: false,
        overrides: [
          budgetOverlayViewProvider.overrideWithValue(
            AsyncValue.data(_overlay()),
          ),
        ],
      );
      expect(
        find.bySemanticsLabel(RegExp('Budget progress chart')),
        findsOneWidget,
      );
    });

    testWidgets('net-worth chart announces a labeled summary region', (
      tester,
    ) async {
      await _pumpCard(
        tester,
        const NetWorthChartCard(),
        colorBlindSafe: false,
        overrides: [
          netWorthTrendViewProvider.overrideWithValue(
            AsyncValue.data(_netWorth()),
          ),
        ],
      );
      expect(
        find.bySemanticsLabel(RegExp('Net worth trend chart')),
        findsOneWidget,
      );
    });
  });
}
