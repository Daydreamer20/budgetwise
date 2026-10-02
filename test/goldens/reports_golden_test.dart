import 'package:budgetwise/core/money/number_format_override.dart';
import 'package:budgetwise/core/tips/feature_tips.dart';
import 'package:budgetwise/core/tips/feature_tips_providers.dart';
import 'package:budgetwise/features/ai/data/ai_insights_providers.dart';
import 'package:budgetwise/features/ai/data/ai_providers.dart';
import 'package:budgetwise/features/budgets/data/budgets_providers.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:budgetwise/features/reports/reports_screen.dart';
import 'package:budgetwise/features/security/data/privacy_providers.dart';
import 'package:budgetwise/features/settings/data/app_settings_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'golden_fixtures.dart';
import 'golden_harness.dart';

/// Provider overrides pinning every data source the reports screen
/// reads. The period selection is a fixed custom range (September 2026),
/// so no preset resolution can depend on the system clock; every chart
/// renders a fixture view model with fixed dates.
List<Override> _reportsOverrides() => [
  reportPeriodSelectionProvider.overrideWith((ref) => goldenPeriodSelection()),
  reportsMonthStartDayProvider.overrideWithValue(1),
  reportCurrenciesProvider.overrideWithValue(const AsyncValue.data(['PHP'])),
  donutViewProvider.overrideWithValue(AsyncValue.data(goldenDonutView())),
  incomeExpenseBarsViewProvider.overrideWithValue(
    AsyncValue.data(goldenBarsView()),
  ),
  dailySpendViewProvider.overrideWithValue(
    AsyncValue.data(goldenDailySpendView()),
  ),
  budgetOverlayViewProvider.overrideWithValue(
    AsyncValue.data(goldenBudgetOverlayView()),
  ),
  netWorthTrendViewProvider.overrideWithValue(
    AsyncValue.data(goldenNetWorth()),
  ),
  insightsViewProvider.overrideWithValue(AsyncValue.data(goldenInsightsView())),
  // The AI insights card reads its flag from settings; pin it on so
  // the goldens never touch the real database.
  insightsV2EnabledProvider.overrideWithValue(const AsyncValue.data(true)),
  aiInsightsViewProvider.overrideWithValue(
    AsyncValue.data(goldenAiInsightsView()),
  ),
  savingsRateViewProvider.overrideWithValue(
    AsyncValue.data(goldenSavingsRateView()),
  ),
  periodComparisonViewProvider.overrideWithValue(
    AsyncValue.data(goldenComparisonView()),
  ),
  activeBudgetsProvider.overrideWithValue(const AsyncValue.data([])),
  privacyModeProvider.overrideWithValue(const AsyncValue.data(false)),
  // The feature-discovery tips read seen-flags from settings; pin them to
  // seen so the goldens never touch the real database and stay
  // byte-identical.
  tipVisibleProvider(FeatureTipId.reports)
      .overrideWith((ref) => Stream.value(false)),
  // The chart cards read the color-blind-safe toggle from settings; pin it
  // to the default (off) so the goldens never touch the real database.
  colorBlindSafeChartsProvider.overrideWithValue(const AsyncValue.data(false)),
  numberFormatOptionProvider.overrideWithValue(
    const AsyncValue.data(NumberFormatOption.followLocale),
  ),
];

/// Scrolls the donut card ("Spending by category") into view, mirroring
/// the scroll helper in `reports_screen_test.dart`.
Future<void> _scrollToDonut(WidgetTester tester) async {
  final scrollable = find.byType(Scrollable).first;
  await tester.scrollUntilVisible(
    find.text('Spending by category', skipOffstage: false),
    100,
    scrollable: scrollable,
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadGoldenFonts);

  for (final config in goldenConfigs) {
    testWidgets('reports top ${config.name}', (tester) async {
      await pumpGolden(
        tester,
        screen: const ReportsScreen(),
        overrides: _reportsOverrides(),
        config: config,
      );

      expect(find.text('Reports'), findsOneWidget);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('reports_top_${config.name}.png'),
      );
    });

    testWidgets('reports charts ${config.name}', (tester) async {
      await pumpGolden(
        tester,
        screen: const ReportsScreen(),
        overrides: _reportsOverrides(),
        config: config,
      );

      await _scrollToDonut(tester);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('reports_charts_${config.name}.png'),
      );
    });
  }
}
