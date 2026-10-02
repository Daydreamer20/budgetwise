import 'dart:async';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/budgets.dart';
import 'package:budgetwise/core/money/money.dart';
import 'package:budgetwise/core/money/money_format.dart';
import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/core/tips/feature_tip_card.dart';
import 'package:budgetwise/core/tips/feature_tips.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/core/widgets/empty_state.dart';
import 'package:budgetwise/core/widgets/skeleton_box.dart';
import 'package:budgetwise/features/budgets/data/budgets_providers.dart';
import 'package:budgetwise/features/budgets/data/threshold_alerts.dart';
import 'package:budgetwise/features/budgets/domain/budget_progress.dart';
import 'package:budgetwise/features/budgets/presentation/archived_budgets_screen.dart';
import 'package:budgetwise/features/budgets/presentation/budget_editor_sheet.dart';
import 'package:budgetwise/features/budgets/presentation/budget_format.dart';
import 'package:budgetwise/features/budgets/presentation/budget_progress_bar.dart';
import 'package:budgetwise/features/security/data/privacy_providers.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Active budgets list.
///
/// Each row watches its own [budgetViewProvider] so progress bars update
/// live as transactions land. Reached at `/budgets`.
class BudgetsScreen extends ConsumerWidget {
  /// Creates the budgets list.
  const new({super.key});

  void _openEditor(BuildContext context) {
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => const BudgetEditorSheet(),
      ),
    );
  }

  void _openArchived(BuildContext context) {
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => const ArchivedBudgetsScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final budgetsAsync = ref.watch(activeBudgetsProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.budgetTitle, key: const Key('budgetsTitle')),
        actions: [
          IconButton(
            key: const Key('archivedBudgetsButton'),
            icon: const Icon(Icons.archive_outlined),
            tooltip: l10n.budgetArchived,
            onPressed: () => _openArchived(context),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        key: const Key('addBudgetButton'),
        tooltip: l10n.budgetAdd,
        onPressed: () => _openEditor(context),
        child: const Icon(Icons.add),
      ),
      body: budgetsAsync.when(
        data: (budgets) {
          if (budgets.isEmpty) {
            return EmptyState(
              icon: Icons.pie_chart_outline,
              title: l10n.budgetEmptyTitle,
              body: l10n.budgetEmptyBody,
              actionLabel: l10n.budgetAdd,
              actionKey: const Key('emptyBudgetAddButton'),
              onAction: () => _openEditor(context),
            );
          }
          return Column(
            children: [
              FeatureTipCard(
                tipId: FeatureTipId.budgets,
                icon: Icons.lightbulb_outlined,
                title: l10n.tipBudgetsTitle,
                body: l10n.tipBudgetsBody,
              ),
              const _ThresholdBanner(),
              const _ThresholdAlertTip(),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  itemCount: budgets.length,
                  itemBuilder: (context, index) =>
                      _BudgetRow(budget: budgets[index]),
                ),
              ),
            ],
          );
        },
        loading: () => const BudgetsListSkeleton(),
        error: (_, _) => Center(child: Text(l10n.budgetLoadError)),
      ),
    );
  }
}

/// Dismissible banner for the latest unacknowledged threshold alert.
///
/// Shows the most recent event ("Budget 'Groceries' reached 80%") with a
/// "+N more alerts" subline when several are pending. Dismissing
/// acknowledges just that event; the next pending one (if any) takes its
/// place. Renders nothing when there are no unacknowledged events.
class _ThresholdBanner extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final events = ref.watch(thresholdAlertsProvider);
    if (events.isEmpty) return const SizedBox.shrink();
    final latest = events.last;
    final extra = events.length - 1;
    final rawName = latest.budgetName;
    final name = (rawName == null || rawName.isEmpty)
        ? l10n.budgetUnnamed
        : rawName;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.sm,
        AppSpacing.sm,
        AppSpacing.sm,
        0,
      ),
      child: MaterialBanner(
        key: const Key('thresholdBanner'),
        leading: const Icon(Icons.notifications_active_outlined),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.budgetThresholdReached(
                name,
                formatBasisPointsPercent(latest.thresholdBps),
              ),
            ),
            if (extra > 0)
              Text(
                l10n.budgetThresholdMore(extra),
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('thresholdBannerDismiss'),
            icon: const Icon(Icons.close),
            tooltip: l10n.budgetThresholdDismiss,
            onPressed: () =>
                ref.read(thresholdAlertsProvider.notifier).acknowledge(latest),
          ),
        ],
      ),
    );
  }
}

/// One-time tip shown below the threshold banner the first time any
/// budget-threshold alert appears (PLAN.md Phase 7, Task 6).
///
/// Renders nothing once dismissed; the banner itself is untouched.
class _ThresholdAlertTip extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final events = ref.watch(thresholdAlertsProvider);
    if (events.isEmpty) return const SizedBox.shrink();
    return FeatureTipCard(
      tipId: FeatureTipId.thresholdAlert,
      icon: Icons.notifications_active_outlined,
      title: l10n.tipThresholdTitle,
      body: l10n.tipThresholdBody,
    );
  }
}

/// One budget row: name, animated progress bar, spent/of, percent,
/// days left, pacing label, archive action. Tapping opens the detail.
class _BudgetRow extends ConsumerWidget {
  const new({required this.budget});

  final Budget budget;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final theme = Theme.of(context);
    final viewAsync = ref.watch(budgetViewProvider(budget.id));
    final rawName = budget.name;
    final name = (rawName == null || rawName.isEmpty)
        ? l10n.budgetUnnamed
        : rawName;

    return Card(
      child: ListTile(
        key: Key('budgetRow-${budget.id}'),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        title: Text(name, style: theme.textTheme.titleMedium),
        subtitle: viewAsync.when(
          data: (view) {
            if (view == null) {
              return Text(l10n.budgetLoadError);
            }
            return _RowProgress(view: view, localeTag: localeTag);
          },
          loading: () =>
              const SizedBox(height: 8, child: LinearProgressIndicator()),
          error: (_, _) => Text(l10n.budgetLoadError),
        ),
        trailing: IconButton(
          key: Key('archiveBudget-${budget.id}'),
          icon: const Icon(Icons.archive_outlined),
          tooltip: l10n.budgetArchive,
          onPressed: () => ref
              .read(budgetServiceProvider)
              .setBudgetArchived(budget.id, archived: true),
        ),
        onTap: () => context.push('/budgets/${budget.id}'),
      ),
    );
  }
}

/// Progress block under the row title.
class _RowProgress extends ConsumerWidget {
  const new({required this.view, required this.localeTag});

  final BudgetView view;
  final String localeTag;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final progress = view.aggregate.progress;
    final health = budgetHealth(progress);
    final healthColor = budgetHealthColor(health, theme);
    final currencyCode = view.budget.currencyCode;
    final privacyMode = ref.watch(privacyModeProvider).value ?? false;

    String money(int minor) => privacyMode
        ? privacyMaskedAmount
        : formatMoney(
            Money(minorUnits: minor, currencyCode: currencyCode),
            locale: localeTag,
          );

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (view.budget.periodType == BudgetPeriodType.custom)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Text(
                budgetPeriodHeaderLabel(
                  DatePeriod(
                    start: progress.periodStart,
                    end: progress.periodEnd,
                  ),
                  BudgetPeriodType.custom,
                  l10n,
                  localeTag,
                ),
                key: Key('budgetOneTimeRange-${view.budget.id}'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          BudgetProgressBar(
            percentBasisPoints: progress.percentUsedBasisPoints,
            health: health,
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  l10n.budgetSpentOf(
                    money(progress.spentMinor),
                    money(progress.effectiveBudgetMinor),
                  ),
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              Text(
                formatBasisPointsPercent(progress.percentUsedBasisPoints),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: healthColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                progress.overBudget
                    ? l10n.budgetOver
                    : budgetPacingLabel(progress.pacing, l10n),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: healthColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                l10n.budgetDaysLeft(progress.daysRemaining),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
