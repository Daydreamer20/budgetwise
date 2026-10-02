import 'dart:async';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/core/widgets/money_text.dart';
import 'package:budgetwise/core/widgets/skeleton_box.dart';
import 'package:budgetwise/features/accounts/data/accounts_providers.dart';
import 'package:budgetwise/features/budgets/data/budgets_providers.dart';
import 'package:budgetwise/features/budgets/domain/budget_progress.dart';
import 'package:budgetwise/features/budgets/presentation/budget_editor_sheet.dart';
import 'package:budgetwise/features/budgets/presentation/budget_format.dart';
import 'package:budgetwise/features/budgets/presentation/budget_progress_bar.dart';
import 'package:budgetwise/features/dashboard/data/dashboard_budgets_providers.dart';
import 'package:budgetwise/features/dashboard/data/dashboard_providers.dart';
import 'package:budgetwise/features/debts/presentation/dashboard_debts_card.dart';
import 'package:budgetwise/features/goals/presentation/dashboard_goals_card.dart';
import 'package:budgetwise/features/security/data/privacy_providers.dart';
import 'package:budgetwise/features/transactions/data/transactions_providers.dart';
import 'package:budgetwise/features/transactions/domain/transaction_groups.dart';
import 'package:budgetwise/features/transactions/presentation/quick_add_sheet.dart';
import 'package:budgetwise/features/transactions/presentation/transaction_tile.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

/// Home dashboard: current-period summary card plus recent transactions.
///
/// The summary and the recent list stream in reactively — adds, edits and
/// deletes appear without a restart. Empty states guide the user to add a
/// first account or a first transaction.
class DashboardScreen extends ConsumerWidget {
  /// Creates the dashboard screen.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final accounts = ref.watch(accountsStreamProvider);
    final recent = ref.watch(recentTransactionsProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.navDashboard),
        actions: [
          const _PrivacyToggle(),
          IconButton(
            key: const Key('settingsButton'),
            icon: const Icon(Icons.settings_outlined),
            tooltip: l10n.settingsTitle,
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: _whenReady(
        accounts: accounts,
        recent: recent,
        loading: () => const DashboardSkeleton(),
        error: () => Center(child: Text(l10n.dashLoadFailed)),
        data: (accountList, recentList) {
          if (accountList.isEmpty) {
            return const _NoAccountsState();
          }
          if (recentList.isEmpty) {
            return const _NoTransactionsState();
          }
          return _DashboardBody(accounts: accountList, recent: recentList);
        },
      ),
    );
  }

  /// Combines the two stream providers into a single loading/error/data
  /// branch.
  Widget _whenReady({
    required AsyncValue<List<Account>> accounts,
    required AsyncValue<List<Transaction>> recent,
    required Widget Function() loading,
    required Widget Function() error,
    required Widget Function(List<Account>, List<Transaction>) data,
  }) {
    if (accounts is AsyncLoading || recent is AsyncLoading) {
      return loading();
    }
    if (accounts is AsyncError || recent is AsyncError) {
      return error();
    }
    return data(accounts.value ?? const [], recent.value ?? const []);
  }
}

/// The populated dashboard: period summary card plus recent transactions.
class _DashboardBody extends ConsumerWidget {
  const new({required this.accounts, required this.recent});

  final List<Account> accounts;
  final List<Transaction> recent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accountsById = {for (final a in accounts) a.id: a};
    final categoriesById = {
      for (final c
          in ref.watch(categoriesStreamProvider(CategoryKind.expense)).value ??
              <Category>[])
        c.id: c,
      for (final c
          in ref.watch(categoriesStreamProvider(CategoryKind.income)).value ??
              <Category>[])
        c.id: c,
    };
    return ListView(
      children: [
        const _BudgetCardSection(),
        const DashboardGoalsCard(),
        const DashboardDebtsCard(),
        _SummaryCard(accounts: accounts),
        const _RecentSectionHeader(),
        for (final transaction in recent)
          TransactionTile(
            transaction: transaction,
            accountsById: accountsById,
            categoriesById: categoriesById,
          ),
      ],
    );
  }
}

/// Current-period income/expense/net card, one block per currency.
///
/// Currencies with no transactions this period show zeros, so the card
/// always reflects the accounts the user has.
class _SummaryCard extends ConsumerWidget {
  const new({required this.accounts});

  final List<Account> accounts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final period = ref.watch(currentPeriodProvider);
    final totals = ref.watch(dashboardTotalsProvider);
    final currencyCodes = {
      for (final a in accounts) a.currencyCode,
      ...totals.keys,
    }.toList()..sort();
    return Card(
      margin: const EdgeInsets.all(AppSpacing.md),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              DateFormat.yMMM(localeTag).format(period.start),
              style: theme.textTheme.titleMedium,
            ),
            for (final code in currencyCodes)
              _TotalsBlock(
                totals: totals[code] ?? const SignedTotals(),
                currencyCode: code,
              ),
          ],
        ),
      ),
    );
  }
}

class _TotalsBlock extends StatelessWidget {
  const new({required this.totals, required this.currencyCode});

  final SignedTotals totals;
  final String currencyCode;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    Widget amount(int minor, {bool signed = false, Color? color}) => MoneyText(
      minorUnits: minor,
      currencyCode: currencyCode,
      signed: signed,
      style: theme.textTheme.bodyMedium?.copyWith(color: color),
    );
    Widget row(String kind, String label, Widget value) => Padding(
      key: Key('dashTotal-$kind-$currencyCode'),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: theme.textTheme.bodyMedium),
          value,
        ],
      ),
    );
    final net = totals.netMinor;
    return Column(
      children: [
        const Divider(),
        row(
          'income',
          l10n.txMonthIncome,
          amount(totals.incomeMinor, color: theme.colorScheme.primary),
        ),
        row(
          'expenses',
          l10n.txMonthExpenses,
          amount(totals.expenseMinor, color: theme.colorScheme.error),
        ),
        row(
          'net',
          l10n.txMonthNet,
          amount(
            net,
            signed: true,
            color: net < 0
                ? theme.colorScheme.error
                : theme.colorScheme.primary,
          ),
        ),
      ],
    );
  }
}

/// One-tap privacy-mode toggle (PLAN.md L2): hides every money amount in
/// the app behind the privacy mask while on.
class _PrivacyToggle extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final privacyMode = ref.watch(privacyModeProvider).value ?? false;
    return IconButton(
      key: const Key('privacyToggle'),
      icon: Icon(
        privacyMode ? Icons.visibility_off : Icons.visibility_outlined,
        semanticLabel: l10n.privacyToggleDescription,
      ),
      tooltip: privacyMode ? l10n.privacyToggleOff : l10n.privacyToggleOn,
      onPressed: () => unawaited(
        ref.read(privacySettingsProvider).setPrivacyMode(enabled: !privacyMode),
      ),
    );
  }
}

/// Recent-transactions section header with a link to the full list.
class _RecentSectionHeader extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.sm,
        AppSpacing.xs,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            l10n.dashRecentTitle,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          TextButton(
            key: const Key('dashSeeAll'),
            onPressed: () => context.go('/transactions'),
            child: Text(l10n.dashSeeAll),
          ),
        ],
      ),
    );
  }
}

/// Budget card: top budgets by risk plus the per-currency
/// "safe to spend today" figure.
///
/// Sits above the period summary card — it is the most actionable number
/// on the screen. Reuses the per-budget progress views from
/// [budgetViewProvider] via [dashboardBudgetsProvider]; nothing is
/// recomputed a second way. While any piece is still loading the section
/// renders nothing; with no active budgets it renders [_NoBudgetsCta].
class _BudgetCardSection extends ConsumerWidget {
  /// Creates the section.
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final budgets = ref.watch(dashboardBudgetsProvider);
    if (budgets == null) return const SizedBox.shrink();
    if (budgets.topByRisk.isEmpty) return const _NoBudgetsCta();
    return Card(
      key: const Key('dashBudgetsCard'),
      margin: const EdgeInsets.all(AppSpacing.md),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.dashBudgetsTitle, style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            _SafeToSpendBlock(safeToSpend: budgets.safeToSpendByCurrency),
            for (final view in budgets.topByRisk) _BudgetRow(view: view),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                key: const Key('dashBudgetsSeeAll'),
                onPressed: () => context.go('/budgets'),
                child: Text(l10n.dashSeeAllBudgets),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The "safe to spend today" figure: one row per currency.
///
/// Amounts come from [DashboardBudgets.safeToSpendByCurrency] (minor
/// units); currency codes are data, not UI strings.
class _SafeToSpendBlock extends StatelessWidget {
  /// Creates the block.
  const new({required this.safeToSpend});

  /// Currency code → safe-to-spend-today in minor units.
  final Map<String, int> safeToSpend;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final codes = safeToSpend.keys.toList()..sort();
    if (codes.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.dashSafeToSpendTitle, style: theme.textTheme.labelLarge),
        for (final code in codes)
          Padding(
            key: Key('dashSafeToSpend-$code'),
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(code, style: theme.textTheme.bodyMedium),
                MoneyText(
                  minorUnits: safeToSpend[code] ?? 0,
                  currencyCode: code,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        const Divider(),
      ],
    );
  }
}

/// One budget row: name, percent, mini progress bar, remaining.
///
/// Tapping opens the budget detail screen; the bar reuses
/// [BudgetProgressBar] with the Task 3 health colors.
class _BudgetRow extends StatelessWidget {
  /// Creates the row.
  const new({required this.view});

  /// The budget's progress view.
  final BudgetView view;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final budget = view.budget;
    final progress = view.aggregate.progress;
    final health = budgetHealth(progress);
    return InkWell(
      key: Key('dashBudgetRow-${budget.id}'),
      onTap: () => context.push('/budgets/${budget.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    budget.name ?? l10n.budgetUnnamed,
                    style: theme.textTheme.titleSmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  formatBasisPointsPercent(progress.percentUsedBasisPoints),
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: budgetHealthColor(health, theme),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            BudgetProgressBar(
              percentBasisPoints: progress.percentUsedBasisPoints,
              health: health,
              height: 6,
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(l10n.dashRemaining, style: theme.textTheme.bodySmall),
                MoneyText(
                  minorUnits: progress.remainingMinor,
                  currencyCode: budget.currencyCode,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: health == BudgetHealth.over
                        ? theme.colorScheme.error
                        : null,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact empty state for the dashboard budgets section.
///
/// Shown when there are no active budgets; the CTA opens the budget
/// editor sheet.
class _NoBudgetsCta extends StatelessWidget {
  /// Creates the CTA card.
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Card(
      key: const Key('dashBudgetsEmpty'),
      margin: const EdgeInsets.all(AppSpacing.md),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.dashNoBudgetsTitle,
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    l10n.dashNoBudgetsBody,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            FilledButton.tonal(
              key: const Key('dashNoBudgetsCta'),
              onPressed: () => unawaited(
                showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => const BudgetEditorSheet(),
                ),
              ),
              child: Text(l10n.dashCreateBudget),
            ),
          ],
        ),
      ),
    );
  }
}

/// Empty state shown before the user has any account.
class _NoAccountsState extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.account_balance_outlined,
              size: 64,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(l10n.dashNoAccountsTitle, style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.dashNoAccountsBody,
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.md),
            FilledButton(
              key: const Key('dashNoAccountsCta'),
              onPressed: () => context.go('/accounts'),
              child: Text(l10n.accountsAdd),
            ),
          ],
        ),
      ),
    );
  }
}

/// Empty state shown once accounts exist but no transaction was recorded.
class _NoTransactionsState extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 64,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              l10n.dashNoTransactionsTitle,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.dashNoTransactionsBody,
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.md),
            FilledButton(
              key: const Key('dashNoTransactionsCta'),
              onPressed: () => unawaited(
                showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => const QuickAddSheet(),
                ),
              ),
              child: Text(l10n.txAddTransaction),
            ),
          ],
        ),
      ),
    );
  }
}
