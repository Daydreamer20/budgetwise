import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/money/number_format_override.dart';
import 'package:budgetwise/core/tips/feature_tips.dart';
import 'package:budgetwise/core/tips/feature_tips_providers.dart';
import 'package:budgetwise/features/accounts/data/accounts_providers.dart';
import 'package:budgetwise/features/ai/data/ai_insights_providers.dart';
import 'package:budgetwise/features/ai/data/ai_providers.dart';
import 'package:budgetwise/features/budgets/data/budgets_providers.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:budgetwise/features/reports/reports_screen.dart';
import 'package:budgetwise/features/security/data/privacy_providers.dart';
import 'package:budgetwise/features/settings/data/app_settings_providers.dart';
import 'package:budgetwise/features/setup/data/setup_providers.dart';
import 'package:budgetwise/features/transactions/data/transaction_list_providers.dart';
import 'package:budgetwise/features/transactions/data/transactions_providers.dart';
import 'package:budgetwise/features/transactions/transactions_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'golden_fixtures.dart';
import 'golden_harness.dart';

/// Landscape-tablet configs: 1280x800 is both wide enough for the
/// two-pane layouts (>= 840dp) and landscape, so these captures cover
/// the Phase 7 Task 5 responsive work. Kept separate from [goldenConfigs]
/// so the existing portrait goldens are unaffected.
const List<GoldenConfig> _landscapeTabletConfigs = [
  GoldenConfig(
    name: 'tablet_landscape_light',
    size: Size(1280, 800),
    brightness: Brightness.light,
  ),
  GoldenConfig(
    name: 'tablet_landscape_dark',
    size: Size(1280, 800),
    brightness: Brightness.dark,
  ),
];

/// Provider overrides pinning every data source the transactions screen
/// reads. The loaded month is the fixed September 2026 fixture window
/// (no `DateTime.now()` anywhere) and the newest fixture transaction is
/// pre-selected, so the right pane renders the detail inline.
List<Override> _transactionsOverrides() {
  final transactions = goldenTransactions();
  return [
    loadedMonthsProvider.overrideWithBuild(
      (ref, notifier) => [goldenSeptember()],
    ),
    pagedTransactionsProvider.overrideWithValue(AsyncValue.data(transactions)),
    accountsStreamProvider.overrideWithValue(AsyncValue.data(goldenAccounts())),
    categoriesStreamProvider(CategoryKind.expense)
        .overrideWithValue(AsyncValue.data(goldenExpenseCategories())),
    categoriesStreamProvider(CategoryKind.income)
        .overrideWithValue(AsyncValue.data(goldenIncomeCategories())),
    transactionStreamProvider('gt-1')
        .overrideWithValue(AsyncValue.data(transactions.first)),
    categoryStreamProvider('gc-groceries')
        .overrideWithValue(AsyncValue.data(goldenExpenseCategories().first)),
    // Pre-select the newest fixture transaction for the right pane.
    selectedTransactionIdProvider.overrideWith((ref) => 'gt-1'),
    monthStartDayProvider.overrideWithValue(const AsyncValue.data(1)),
    privacyModeProvider.overrideWithValue(const AsyncValue.data(false)),
    numberFormatOptionProvider.overrideWithValue(
      const AsyncValue.data(NumberFormatOption.followLocale),
    ),
  ];
}

/// Provider overrides pinning every data source the reports screen
/// reads (same fixtures as the portrait reports goldens): a fixed
/// custom September 2026 period selection, so no preset resolution can
/// depend on the system clock.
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

void main() {
  setUpAll(loadGoldenFonts);

  for (final config in _landscapeTabletConfigs) {
    testWidgets('responsive transactions ${config.name}', (tester) async {
      await pumpGolden(
        tester,
        screen: const TransactionsScreen(),
        overrides: _transactionsOverrides(),
        config: config,
      );

      expect(find.text('Transactions'), findsOneWidget);
      // The right pane renders the selected transaction's detail inline.
      expect(find.byKey(const Key('transactionDetailAmount')), findsOneWidget);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('responsive_transactions_${config.name}.png'),
      );
    });

    testWidgets('responsive reports ${config.name}', (tester) async {
      await pumpGolden(
        tester,
        screen: const ReportsScreen(),
        overrides: _reportsOverrides(),
        config: config,
      );

      expect(find.text('Reports'), findsOneWidget);
      // Scroll the donut to the top so the capture shows the two-column
      // chart layout and the landscape chart treatment.
      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('Spending by category', skipOffstage: false),
        100,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('responsive_reports_${config.name}.png'),
      );
    });
  }
}
