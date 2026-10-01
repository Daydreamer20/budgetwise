import 'dart:async';

import 'package:budgetwise/core/database/daos/goals_dao.dart';
import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/features/goals/data/goals_providers.dart';
import 'package:budgetwise/features/goals/domain/goal_progress.dart';
import 'package:budgetwise/features/goals/presentation/goal_amount_text.dart';
import 'package:budgetwise/features/goals/presentation/goal_editor_sheet.dart';
import 'package:budgetwise/features/goals/presentation/goal_format.dart';
import 'package:budgetwise/features/goals/presentation/goal_progress_ring.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Active savings goals list.
///
/// Each row shows a progress ring fed by the goals-with-saved stream.
/// Reached at `/goals`.
class GoalsScreen extends ConsumerWidget {
  /// Creates the goals list.
  const new({super.key});

  void _openEditor(BuildContext context) {
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => const GoalEditorSheet(),
      ),
    );
  }

  void _openArchived(BuildContext context) {
    unawaited(context.push('/goals/archived'));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final goalsAsync = ref.watch(activeGoalsProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.goalTitle, key: const Key('goalsTitle')),
        actions: [
          IconButton(
            key: const Key('archivedGoalsButton'),
            icon: const Icon(Icons.archive_outlined),
            tooltip: l10n.goalArchived,
            onPressed: () => _openArchived(context),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        key: const Key('addGoalButton'),
        tooltip: l10n.goalAdd,
        onPressed: () => _openEditor(context),
        child: const Icon(Icons.add),
      ),
      body: goalsAsync.when(
        data: (goals) {
          if (goals.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l10n.goalEmptyTitle,
                      style: Theme.of(context).textTheme.titleMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(l10n.goalEmptyBody, textAlign: TextAlign.center),
                  ],
                ),
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(AppSpacing.sm),
            itemCount: goals.length,
            itemBuilder: (context, index) => _GoalRow(entry: goals[index]),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(l10n.goalLoadFailed)),
      ),
    );
  }
}

/// One goal row: icon avatar, name, saved/target, target date, progress
/// ring, archive action. Tapping opens the goal detail screen.
class _GoalRow extends ConsumerWidget {
  const new({required this.entry});

  final GoalWithSaved entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final theme = Theme.of(context);
    final goal = entry.goal;
    final color = goalColor(goal);
    final progressBps = goalProgressBasisPoints(
      savedMinor: entry.savedMinor,
      targetMinor: goal.targetAmountMinor,
    );
    final complete = entry.savedMinor >= goal.targetAmountMinor;

    return Card(
      child: ListTile(
        key: Key('goalRow-${goal.id}'),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.15),
          child: Icon(goalIconData(goal), color: color),
        ),
        title: Text(goal.name, style: theme.textTheme.titleMedium),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: AppSpacing.xs),
            GoalSavedOfTarget(
              savedMinor: entry.savedMinor,
              targetMinor: goal.targetAmountMinor,
              currencyCode: goal.currencyCode,
              style: theme.textTheme.bodyMedium,
            ),
            Text(
              complete
                  ? l10n.goalComplete
                  : goalTargetDateLabel(goal.targetDate, l10n, localeTag),
              style: theme.textTheme.bodySmall?.copyWith(
                color: complete
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
                fontWeight: complete ? FontWeight.w600 : null,
              ),
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            GoalProgressRing(
              progressBasisPoints: progressBps,
              color: color,
              size: 52,
            ),
            IconButton(
              key: Key('archiveGoal-${goal.id}'),
              icon: const Icon(Icons.archive_outlined),
              tooltip: l10n.goalArchive,
              onPressed: () => ref
                  .read(goalsServiceProvider)
                  .setGoalArchived(goal.id, archived: true),
            ),
          ],
        ),
        onTap: () => context.push('/goals/${goal.id}'),
      ),
    );
  }
}
