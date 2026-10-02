import 'package:budgetwise/core/database/daos/debts_dao.dart';
import 'package:budgetwise/core/database/daos/goals_dao.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/money/number_format_override.dart';
import 'package:budgetwise/features/accounts/data/accounts_providers.dart';
import 'package:budgetwise/features/budgets/data/budgets_providers.dart';
import 'package:budgetwise/features/dashboard/dashboard_screen.dart';
import 'package:budgetwise/features/dashboard/data/dashboard_budgets_providers.dart';
import 'package:budgetwise/features/dashboard/data/dashboard_providers.dart';
import 'package:budgetwise/features/debts/data/debts_providers.dart';
import 'package:budgetwise/features/goals/data/goals_providers.dart';
import 'package:budgetwise/features/security/data/privacy_providers.dart';
import 'package:budgetwise/features/settings/data/app_settings_providers.dart';
import 'package:budgetwise/features/transactions/data/transactions_providers.dart';
import 'package:budgetwise/features/transactions/domain/transaction_groups.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'golden_fixtures.dart';
import 'golden_harness.dart';

/// Provider overrides pinning every data source the dashboard reads, so
/// the golden never touches the database or the system clock.
List<Override> _dashboardOverrides() {
  final transactions = goldenTransactions();
  return [
    accountsStreamProvider.overrideWithValue(AsyncValue.data(goldenAccounts())),
    recentTransactionsProvider.overrideWithValue(AsyncValue.data(transactions)),
    currentPeriodTransactionsProvider.overrideWithValue(
      AsyncValue.data(transactions),
    ),
    currentPeriodProvider.overrideWithValue(goldenSeptember()),
    dashboardTotalsProvider.overrideWithValue(
      summarizeByCurrency(transactions),
    ),
    categoriesStreamProvider.overrideWith(
      (ref, kind) => Stream.value(
        kind == CategoryKind.expense
            ? goldenExpenseCategories()
            : goldenIncomeCategories(),
      ),
    ),
    activeBudgetsProvider.overrideWithValue(AsyncValue.data(goldenBudgets())),
    dashboardBudgetsProvider.overrideWithValue(goldenDashboardBudgets()),
    // The goals card's stream: pinned empty so the golden never touches
    // the real database and always captures the empty-goals state.
    activeGoalsProvider.overrideWithValue(
      const AsyncValue.data(<GoalWithSaved>[]),
    ),
    // Same for the debts card: pinned empty, always the empty-debts
    // state.
    openDebtsProvider.overrideWithValue(
      const AsyncValue.data(<DebtWithRemaining>[]),
    ),
    privacyModeProvider.overrideWithValue(const AsyncValue.data(false)),
    numberFormatOptionProvider.overrideWithValue(
      const AsyncValue.data(NumberFormatOption.followLocale),
    ),
  ];
}

void main() {
  setUpAll(loadGoldenFonts);

  for (final config in goldenConfigs) {
    testWidgets('dashboard ${config.name}', (tester) async {
      await pumpGolden(
        tester,
        screen: const DashboardScreen(),
        overrides: _dashboardOverrides(),
        config: config,
      );

      expect(find.text('Dashboard'), findsOneWidget);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('dashboard_${config.name}.png'),
      );
    });
  }
}
