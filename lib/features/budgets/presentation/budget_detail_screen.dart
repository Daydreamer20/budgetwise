import 'dart:async';

import 'package:budgetwise/core/database/tables/budgets.dart';
import 'package:budgetwise/core/haptics/haptics_providers.dart';
import 'package:budgetwise/core/money/money.dart';
import 'package:budgetwise/core/money/money_format.dart';
import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/budgets/data/budget_service.dart';
import 'package:budgetwise/features/budgets/data/budget_spend.dart';
import 'package:budgetwise/features/budgets/data/budgets_providers.dart';
import 'package:budgetwise/features/budgets/domain/budget_progress.dart';
import 'package:budgetwise/features/budgets/presentation/budget_editor_sheet.dart';
import 'package:budgetwise/features/budgets/presentation/budget_format.dart';
import 'package:budgetwise/features/budgets/presentation/budget_progress_bar.dart';
import 'package:budgetwise/features/security/data/privacy_providers.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Detail screen for one budget: progress header, per-category lines for
/// scoped budgets, and period history.
///
/// Reached at `/budgets/:budgetId`. Pops itself when the budget is
/// deleted (or archived elsewhere).
class BudgetDetailScreen extends ConsumerWidget {
  /// Creates the screen for [budgetId].
  const new({required this.budgetId, super.key});

  /// The budget to show.
  final String budgetId;

  void _openEditor(BuildContext context, BudgetView view) {
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => BudgetEditorSheet(view: view),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    BudgetView view,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.budgetDeleteTitle),
        content: Text(l10n.budgetDeleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.budgetCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.budgetDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    unawaited(ref.read(appHapticsProvider).destructive());
    await ref.read(budgetServiceProvider).deleteBudget(view.budget.id);
    if (context.mounted) Navigator.of(context).pop();
  }

  /// Copies the budget to the next period, unless that copy already
  /// exists — then a localized message explains the block (duplicate
  /// recurring budgets for one period are almost always accidental).
  Future<void> _copyNextPeriod(
    BuildContext context,
    WidgetRef ref,
    BudgetView view,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final service = ref.read(budgetServiceProvider);
    if (await service.nextPeriodCopyExists(view.budget.id)) {
      if (!context.mounted) return;
      // Dismiss any current snackbar so the message shows immediately
      // (showSnackBar would otherwise queue behind it).
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.budgetCopyAlreadyExists)));
      return;
    }
    final newId = await service.copyLastPeriod(view.budget.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l10n.budgetCopied)));
    context.pushReplacement('/budgets/$newId');
  }

  /// Opens the editor prefilled from this one-time budget so the user can
  /// adjust dates/amount and save a new budget (the template flow).
  void _useAsTemplate(BuildContext context, BudgetView view) {
    final template = BudgetDraft.fromBudget(view.budget, [
      for (final entry in view.allocations) entry.allocation,
    ]);
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => BudgetEditorSheet(template: template),
      ),
    );
  }

  Future<void> _toggleArchived(
    BuildContext context,
    WidgetRef ref,
    BudgetView view,
  ) async {
    await ref
        .read(budgetServiceProvider)
        .setBudgetArchived(view.budget.id, archived: !view.budget.isArchived);
    if (context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    ref.listen(budgetStreamProvider(budgetId), (_, next) {
      if (!next.isLoading && next.value == null && context.mounted) {
        Navigator.of(context).pop();
      }
    });
    final viewAsync = ref.watch(budgetViewProvider(budgetId));
    return Scaffold(
      appBar: AppBar(
        title: viewAsync.when(
          data: (view) => Text(
            view?.budget.name ?? l10n.budgetUnnamed,
            key: const Key('budgetDetailTitle'),
          ),
          loading: () => Text(l10n.budgetUnnamed),
          error: (_, _) => Text(l10n.budgetUnnamed),
        ),
        actions: [
          IconButton(
            key: const Key('budgetEditAction'),
            icon: const Icon(Icons.edit_outlined),
            tooltip: l10n.budgetEdit,
            onPressed: () {
              final view = viewAsync.value;
              if (view != null) _openEditor(context, view);
            },
          ),
          PopupMenuButton<String>(
            key: const Key('budgetMenu'),
            tooltip: l10n.budgetMenu,
            onSelected: (action) {
              final view = viewAsync.value;
              if (view == null) return;
              switch (action) {
                case 'report':
                  unawaited(context.push('/budgets/${view.budget.id}/report'));
                case 'copy':
                  unawaited(_copyNextPeriod(context, ref, view));
                case 'template':
                  _useAsTemplate(context, view);
                case 'archive':
                  unawaited(_toggleArchived(context, ref, view));
                case 'delete':
                  unawaited(_confirmDelete(context, ref, view));
              }
            },
            itemBuilder: (context) {
              final budget = viewAsync.value?.budget;
              final archived = budget?.isArchived ?? false;
              // One-time budgets don't recur: they offer "Use as template"
              // instead of "copy to next period".
              final isOneTime = budget?.periodType == BudgetPeriodType.custom;
              return [
                PopupMenuItem(
                  value: 'report',
                  child: Text(l10n.budgetReportMenu),
                ),
                if (isOneTime)
                  PopupMenuItem(
                    value: 'template',
                    child: Text(l10n.budgetUseAsTemplate),
                  )
                else
                  PopupMenuItem(
                    value: 'copy',
                    child: Text(l10n.budgetCopyNext),
                  ),
                PopupMenuItem(
                  value: 'archive',
                  child: Text(
                    archived ? l10n.budgetUnarchive : l10n.budgetArchive,
                  ),
                ),
                PopupMenuItem(value: 'delete', child: Text(l10n.budgetDelete)),
              ];
            },
          ),
        ],
      ),
      body: viewAsync.when(
        data: (view) => view == null
            ? Center(child: Text(l10n.budgetLoadError))
            : _DetailBody(view: view),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(l10n.budgetLoadError)),
      ),
    );
  }
}

/// Scrollable detail content: header, allocations, history.
class _DetailBody extends StatelessWidget {
  const new({required this.view});

  final BudgetView view;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        _ProgressHeader(view: view),
        const SizedBox(height: AppSpacing.md),
        if (view.allocations.isNotEmpty) ...[
          _SectionTitle(title: l10n.budgetAllocations),
          Card(
            child: Column(
              children: [
                for (final entry in view.aggregate.progress.categoryProgress)
                  _CategoryProgressLine(
                    line: entry,
                    categoryName: _categoryName(entry.categoryId),
                    currencyCode: view.budget.currencyCode,
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        _SectionTitle(title: l10n.budgetHistoryTitle),
        Card(
          child: Column(
            children: [
              for (final entry in view.aggregate.history)
                _HistoryLine(
                  entry: entry,
                  periodType: view.budget.periodType,
                  currencyCode: view.budget.currencyCode,
                ),
            ],
          ),
        ),
      ],
    );
  }

  String? _categoryName(String categoryId) {
    for (final entry in view.allocations) {
      if (entry.allocation.categoryId == categoryId) {
        return entry.category.name;
      }
    }
    return null;
  }
}

class _SectionTitle extends StatelessWidget {
  const new({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        left: AppSpacing.xs,
        bottom: AppSpacing.xs,
      ),
      child: Text(title, style: Theme.of(context).textTheme.titleSmall),
    );
  }
}

/// Header card: period, animated bar, spent/available, pacing, extras.
class _ProgressHeader extends ConsumerWidget {
  const new({required this.view});

  final BudgetView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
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

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              budgetPeriodHeaderLabel(
                DatePeriod(
                  start: progress.periodStart,
                  end: progress.periodEnd,
                ),
                view.budget.periodType,
                l10n,
                localeTag,
              ),
              key: const Key('budgetDetailPeriod'),
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            BudgetProgressBar(
              percentBasisPoints: progress.percentUsedBasisPoints,
              health: health,
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  l10n.budgetSpentOf(
                    money(progress.spentMinor),
                    money(progress.effectiveBudgetMinor),
                  ),
                  key: const Key('budgetDetailSpent'),
                  style: theme.textTheme.titleMedium,
                ),
                Text(
                  formatBasisPointsPercent(progress.percentUsedBasisPoints),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: healthColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  budgetPacingLabel(progress.pacing, l10n),
                  style: theme.textTheme.bodyMedium?.copyWith(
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
            const SizedBox(height: AppSpacing.sm),
            const Divider(height: 1),
            const SizedBox(height: AppSpacing.sm),
            _StatRow(
              label: l10n.budgetRemaining,
              value: money(progress.remainingMinor),
              valueColor: progress.overBudget ? theme.colorScheme.error : null,
            ),
            if (progress.carryInMinor != 0)
              _StatRow(
                label: l10n.budgetCarryIn,
                value: money(progress.carryInMinor),
              ),
            _StatRow(
              label: l10n.budgetExpected,
              value: money(progress.expectedSpendByNowMinor),
            ),
            _StatRow(
              label: l10n.budgetProjected,
              value: money(progress.projectedTotalMinor),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const new({required this.label, required this.value, this.valueColor});

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(color: valueColor),
          ),
        ],
      ),
    );
  }
}

/// One per-category allocation line with a mini progress bar.
class _CategoryProgressLine extends ConsumerWidget {
  const new({
    required this.line,
    required this.categoryName,
    required this.currencyCode,
  });

  final CategoryBudgetProgress line;
  final String? categoryName;
  final String currencyCode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final theme = Theme.of(context);
    final health = line.overBudget ? BudgetHealth.over : BudgetHealth.onTrack;
    final privacyMode = ref.watch(privacyModeProvider).value ?? false;
    String money(int minor) => privacyMode
        ? privacyMaskedAmount
        : formatMoney(
            Money(minorUnits: minor, currencyCode: currencyCode),
            locale: localeTag,
          );
    return ListTile(
      leading: const Icon(Icons.label_outline),
      title: Text(categoryName ?? line.categoryId),
      subtitle: BudgetProgressBar(
        percentBasisPoints: line.percentUsedBasisPoints,
        health: health,
        height: 6,
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            l10n.budgetSpentOf(
              money(line.spentMinor),
              money(line.allocatedMinor),
            ),
            style: theme.textTheme.bodyMedium,
          ),
          Text(
            formatBasisPointsPercent(line.percentUsedBasisPoints),
            style: theme.textTheme.bodySmall?.copyWith(
              color: budgetHealthColor(health, theme),
            ),
          ),
        ],
      ),
    );
  }
}

/// One period-history row: range, spent vs effective, remaining.
class _HistoryLine extends ConsumerWidget {
  const new({
    required this.entry,
    required this.periodType,
    required this.currencyCode,
  });

  final BudgetPeriodHistory entry;
  final BudgetPeriodType periodType;
  final String currencyCode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final theme = Theme.of(context);
    final health = entry.overBudget ? BudgetHealth.over : BudgetHealth.onTrack;
    final privacyMode = ref.watch(privacyModeProvider).value ?? false;
    String money(int minor) => privacyMode
        ? privacyMaskedAmount
        : formatMoney(
            Money(minorUnits: minor, currencyCode: currencyCode),
            locale: localeTag,
          );
    // Basis points of spent vs effective for the mini bar (integer math).
    final bps = entry.effectiveMinor > 0
        ? (entry.spentMinor * 10000) ~/ entry.effectiveMinor
        : (entry.spentMinor > 0 ? 10000 : 0);
    return ListTile(
      title: Text(budgetPeriodLabel(entry.period, periodType, l10n, localeTag)),
      subtitle: BudgetProgressBar(
        percentBasisPoints: bps,
        health: health,
        height: 6,
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            l10n.budgetSpentOf(
              money(entry.spentMinor),
              money(entry.effectiveMinor),
            ),
            style: theme.textTheme.bodyMedium,
          ),
          Text(
            l10n.budgetHistoryRemaining(money(entry.remainingMinor)),
            style: theme.textTheme.bodySmall?.copyWith(
              color: entry.overBudget ? theme.colorScheme.error : null,
            ),
          ),
        ],
      ),
    );
  }
}
