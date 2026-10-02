import 'dart:async';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/haptics/haptics_providers.dart';
import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/core/widgets/money_text.dart';
import 'package:budgetwise/features/goals/data/goals_providers.dart';
import 'package:budgetwise/features/goals/domain/goal_progress.dart';
import 'package:budgetwise/features/goals/domain/goal_projection.dart';
import 'package:budgetwise/features/goals/presentation/contribution_sheet.dart';
import 'package:budgetwise/features/goals/presentation/goal_amount_text.dart';
import 'package:budgetwise/features/goals/presentation/goal_editor_sheet.dart';
import 'package:budgetwise/features/goals/presentation/goal_format.dart';
import 'package:budgetwise/features/goals/presentation/goal_progress_ring.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

/// Detail view for one savings goal.
///
/// Reached at `/goals/:goalId`. Shows the progress ring header, the
/// on-track projection card, and the contribution history with
/// linked-transaction badges.
class GoalDetailScreen extends ConsumerWidget {
  /// Creates the detail screen for [goalId].
  const new({required this.goalId, super.key});

  /// The goal's id.
  final String goalId;

  void _openContribution(
    BuildContext context, {
    required ContributionMode mode,
    required Goal goal,
    required int savedMinor,
    GoalContribution? existing,
  }) {
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => ContributionSheet(
          goal: goal,
          mode: mode,
          savedMinor: savedMinor,
          existing: existing,
        ),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.goalDeleteTitle),
        content: Text(l10n.goalDeleteBody),
        actions: [
          TextButton(
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
            onPressed: () => Navigator.of(context).pop(false),
          ),
          TextButton(
            key: const Key('confirmDeleteGoalButton'),
            child: Text(l10n.goalDelete),
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      unawaited(ref.read(appHapticsProvider).destructive());
      await ref.read(goalsServiceProvider).deleteGoal(goalId);
      if (context.mounted) {
        context.pop();
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final detailAsync = ref.watch(goalDetailProvider(goalId));
    return detailAsync.when(
      data: (detail) {
        if (detail == null) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(child: Text(l10n.goalLoadFailed)),
          );
        }
        final goal = detail.goal;
        final color = goalColor(goal);
        return Scaffold(
          appBar: AppBar(
            title: Text(goal.name, key: const Key('goalDetailTitle')),
            actions: [
              PopupMenuButton<String>(
                key: const Key('goalDetailMenu'),
                onSelected: (value) async {
                  final service = ref.read(goalsServiceProvider);
                  switch (value) {
                    case 'edit':
                      unawaited(
                        showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          builder: (_) => GoalEditorSheet(goal: goal),
                        ),
                      );
                    case 'archive':
                      await service.setGoalArchived(
                        goal.id,
                        archived: !goal.isArchived,
                      );
                    case 'delete':
                      await _confirmDelete(context, ref, l10n);
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    key: const Key('goalMenuEdit'),
                    value: 'edit',
                    child: Text(l10n.goalEdit),
                  ),
                  PopupMenuItem(
                    key: const Key('goalMenuArchive'),
                    value: 'archive',
                    child: Text(
                      goal.isArchived ? l10n.goalUnarchive : l10n.goalArchive,
                    ),
                  ),
                  PopupMenuItem(
                    key: const Key('goalMenuDelete'),
                    value: 'delete',
                    child: Text(l10n.goalDelete),
                  ),
                ],
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              _HeaderCard(
                goal: goal,
                savedMinor: detail.savedMinor,
                color: color,
              ),
              const SizedBox(height: AppSpacing.md),
              _ProjectionCard(
                goal: goal,
                savedMinor: detail.savedMinor,
                color: color,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                l10n.goalHistory,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              _HistorySection(
                contributions: detail.contributions,
                goal: goal,
                savedMinor: detail.savedMinor,
                color: color,
                onEdit: (contribution) => _openContribution(
                  context,
                  mode: ContributionMode.edit,
                  goal: goal,
                  savedMinor: detail.savedMinor,
                  existing: contribution,
                ),
              ),
            ],
          ),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('withdrawButton'),
                      icon: const Icon(Icons.remove),
                      label: Text(l10n.goalWithdraw),
                      onPressed: () => _openContribution(
                        context,
                        mode: ContributionMode.withdraw,
                        goal: goal,
                        savedMinor: detail.savedMinor,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('contributeButton'),
                      icon: const Icon(Icons.add),
                      label: Text(l10n.goalContribute),
                      onPressed: () => _openContribution(
                        context,
                        mode: ContributionMode.contribute,
                        goal: goal,
                        savedMinor: detail.savedMinor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
      loading: () => Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(l10n.goalLoadFailed)),
      ),
    );
  }
}

/// Contribution history with a cap + "show more".
///
/// A goal saved over many years can accumulate thousands of contribution
/// rows; building them all eagerly inside the detail [ListView] would jank
/// the screen, so only the newest [_historyPageSize] rows render until the
/// user asks for more. The stream still watches the full history (cheap
/// in SQLite; the widget build is the cost being capped).
class _HistorySection extends StatefulWidget {
  const new({
    required this.contributions,
    required this.goal,
    required this.savedMinor,
    required this.color,
    required this.onEdit,
  });

  final List<GoalContribution> contributions;
  final Goal goal;
  final int savedMinor;
  final Color color;
  final void Function(GoalContribution contribution) onEdit;

  @override
  State<_HistorySection> createState() => _HistorySectionState();
}

/// Initial (and incremental) history page size.
const int _historyPageSize = 50;

class _HistorySectionState extends State<_HistorySection> {
  int _visibleCount = _historyPageSize;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final contributions = widget.contributions;
    if (contributions.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.history_outlined,
                size: 20,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text(
                  l10n.goalHistoryEmpty,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    final visible = contributions.take(_visibleCount).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final contribution in visible)
          _ContributionRow(
            contribution: contribution,
            goal: widget.goal,
            color: widget.color,
            onEdit: () => widget.onEdit(contribution),
          ),
        if (contributions.length > _visibleCount)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: OutlinedButton(
              key: const Key('goalHistoryShowMore'),
              onPressed: () =>
                  setState(() => _visibleCount += _historyPageSize),
              child: Text(l10n.goalHistoryShowMore),
            ),
          ),
      ],
    );
  }
}

/// Header card: big ring, saved/target amounts, target date, remaining.
class _HeaderCard extends StatelessWidget {
  const new({
    required this.goal,
    required this.savedMinor,
    required this.color,
  });

  final Goal goal;
  final int savedMinor;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final theme = Theme.of(context);
    final progressBps = goalProgressBasisPoints(
      savedMinor: savedMinor,
      targetMinor: goal.targetAmountMinor,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Row(
          children: [
            GoalProgressRing(
              progressBasisPoints: progressBps,
              color: color,
              size: 96,
              strokeWidth: 10,
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MoneyText(
                    minorUnits: savedMinor,
                    currencyCode: goal.currencyCode,
                    style: theme.textTheme.headlineSmall,
                  ),
                  GoalSavedOfTarget(
                    savedMinor: savedMinor,
                    targetMinor: goal.targetAmountMinor,
                    currencyCode: goal.currencyCode,
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    goalTargetDateLabel(goal.targetDate, l10n, localeTag),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  GoalRemainingText(
                    savedMinor: savedMinor,
                    targetMinor: goal.targetAmountMinor,
                    currencyCode: goal.currencyCode,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: savedMinor >= goal.targetAmountMinor
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurfaceVariant,
                      fontWeight: savedMinor >= goal.targetAmountMinor
                          ? FontWeight.w600
                          : null,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// On-track projection card: verdict, required monthly saving, current
/// pace, projected completion date.
class _ProjectionCard extends StatelessWidget {
  const new({
    required this.goal,
    required this.savedMinor,
    required this.color,
  });

  final Goal goal;
  final int savedMinor;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final theme = Theme.of(context);
    final projection = projectGoal(
      GoalProjectionInput(
        savedMinor: savedMinor,
        targetMinor: goal.targetAmountMinor,
        startDate: goal.createdAt,
        targetDate: goal.targetDate,
        today: DateTime.now(),
      ),
    );
    final verdict = _verdictLabel(projection, l10n);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  projection.onTrack == true
                      ? Icons.check_circle
                      : projection.onTrack == false
                      ? Icons.warning
                      : Icons.info_outline,
                  color: projection.onTrack == true
                      ? color
                      : projection.onTrack == false
                      ? theme.colorScheme.error
                      : theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  l10n.goalProjectionTitle,
                  style: theme.textTheme.titleMedium,
                ),
                const Spacer(),
                if (verdict != null)
                  Text(
                    verdict,
                    key: const Key('goalProjectionVerdict'),
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: projection.onTrack == true
                          ? theme.colorScheme.primary
                          : projection.onTrack == false
                          ? theme.colorScheme.error
                          : theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            if (projection.requiredMonthlyMinor != null)
              _ProjectionRow(
                label: l10n.goalRequiredMonthly,
                minorUnits: projection.requiredMonthlyMinor,
                currencyCode: goal.currencyCode,
              ),
            if (projection.actualPaceMonthlyMinor != null)
              _ProjectionRow(
                label: l10n.goalActualPace,
                minorUnits: projection.actualPaceMonthlyMinor,
                currencyCode: goal.currencyCode,
              ),
            if (projection.projectedCompletionDate != null)
              _ProjectionRow(
                label: l10n.goalProjectedCompletion,
                value: DateFormat.yMMMd(localeTag)
                    .format(projection.projectedCompletionDate!),
              ),
            if (projection.projectedCompletionDate == null &&
                projection.onTrack == null)
              Text(
                goal.targetDate == null
                    ? l10n.goalNoTargetDateHint
                    : l10n.goalNoPace,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }

  String? _verdictLabel(GoalProjection projection, AppLocalizations l10n) {
    final onTrack = projection.onTrack;
    if (onTrack == null) {
      return null;
    }
    if (goal.targetAmountMinor <= savedMinor) {
      return l10n.goalFunded;
    }
    if (onTrack) {
      return l10n.goalOnTrack;
    }
    final targetDate = goal.targetDate;
    if (targetDate != null && DateTime.now().isAfter(targetDate)) {
      return l10n.goalPastDue;
    }
    return l10n.goalOffTrack;
  }
}

/// One row of the projection card: label + money amount or plain value.
class _ProjectionRow extends StatelessWidget {
  const new({
    required this.label,
    this.minorUnits,
    this.currencyCode,
    this.value,
  }) : assert(
         (minorUnits != null) != (value != null),
         'Provide either an amount or a plain value',
       );

  final String label;
  final int? minorUnits;
  final String? currencyCode;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: theme.textTheme.bodyMedium),
          if (minorUnits != null)
            MoneyText(
              minorUnits: minorUnits!,
              currencyCode: currencyCode!,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            )
          else
            Text(
              value!,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
    );
  }
}

/// One contribution row: signed amount, date, note, linked badge,
/// edit/delete actions.
class _ContributionRow extends ConsumerWidget {
  const new({
    required this.contribution,
    required this.goal,
    required this.color,
    required this.onEdit,
  });

  final GoalContribution contribution;
  final Goal goal;
  final Color color;
  final VoidCallback onEdit;

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.goalDeleteContributionTitle),
        content: Text(l10n.goalDeleteContributionBody),
        actions: [
          TextButton(
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
            onPressed: () => Navigator.of(context).pop(false),
          ),
          TextButton(
            key: const Key('confirmDeleteContributionButton'),
            child: Text(l10n.goalDelete),
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(goalsServiceProvider).deleteContribution(contribution.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final theme = Theme.of(context);
    final isWithdrawal = contribution.amountMinor < 0;
    final note = contribution.note;

    return Card(
      child: ListTile(
        key: Key('contributionRow-${contribution.id}'),
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.15),
          child: Icon(isWithdrawal ? Icons.remove : Icons.add, color: color),
        ),
        title: MoneyText(
          minorUnits: contribution.amountMinor,
          currencyCode: goal.currencyCode,
          style: theme.textTheme.titleMedium,
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(DateFormat.yMd(localeTag).format(contribution.date)),
            if (note != null && note.isNotEmpty) Text(note),
            if (contribution.linkedTransactionId != null)
              Row(
                children: [
                  const Icon(Icons.link, size: 14),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    l10n.goalLinked,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              key: Key('editContribution-${contribution.id}'),
              icon: const Icon(Icons.edit_outlined),
              tooltip: l10n.goalEditContributionTitle,
              onPressed: onEdit,
            ),
            IconButton(
              key: Key('deleteContribution-${contribution.id}'),
              icon: const Icon(Icons.delete_outline),
              tooltip: l10n.goalDelete,
              onPressed: () => _confirmDelete(context, ref, l10n),
            ),
          ],
        ),
      ),
    );
  }
}
