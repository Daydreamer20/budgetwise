import 'package:budgetwise/core/money/number_format_override.dart';
import 'package:budgetwise/core/tips/feature_tips.dart';
import 'package:budgetwise/core/tips/feature_tips_providers.dart';
import 'package:budgetwise/features/budgets/budgets_screen.dart';
import 'package:budgetwise/features/budgets/data/budgets_providers.dart';
import 'package:budgetwise/features/security/data/privacy_providers.dart';
import 'package:budgetwise/features/settings/data/app_settings_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'golden_fixtures.dart';
import 'golden_harness.dart';

/// Provider overrides pinning every data source the budgets screen
/// reads. The per-budget [budgetViewProvider] family is overridden with
/// fixture views built at the pinned [goldenToday], so percents, pacing
/// and "days left" never drift. Threshold alerts stay quiet because the
/// fixture budgets configure no alert thresholds.
List<Override> _budgetsOverrides() {
  final budgets = goldenBudgets();
  final views = {for (final view in goldenBudgetViews()) view.budget.id: view};
  return [
    activeBudgetsProvider.overrideWithValue(AsyncValue.data(budgets)),
    budgetViewProvider.overrideWith(
      (ref, id) => Stream<BudgetView?>.value(views[id]),
    ),
    privacyModeProvider.overrideWithValue(const AsyncValue.data(false)),
    numberFormatOptionProvider.overrideWithValue(
      const AsyncValue.data(NumberFormatOption.followLocale),
    ),
    // The feature-discovery tips read seen-flags from settings; pin them
    // to seen so the goldens never touch the real database and stay
    // byte-identical.
    tipVisibleProvider(FeatureTipId.budgets)
        .overrideWith((ref) => Stream.value(false)),
    tipVisibleProvider(FeatureTipId.thresholdAlert)
        .overrideWith((ref) => Stream.value(false)),
  ];
}

void main() {
  setUpAll(loadGoldenFonts);

  for (final config in goldenConfigs) {
    testWidgets('budgets ${config.name}', (tester) async {
      await pumpGolden(
        tester,
        screen: const BudgetsScreen(),
        overrides: _budgetsOverrides(),
        config: config,
      );

      expect(find.byKey(const Key('budgetRow-gb-groceries')), findsOneWidget);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('budgets_${config.name}.png'),
      );
    });
  }
}
