import 'dart:async';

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

/// Compact savings-goal card for the dashboard.
///
/// Shows the top active goal by progress with its ring, or an empty
/// state with a create CTA when no active goals exist. Tapping the card
/// opens the goals screen. While goals are still loading the section
/// renders nothing.
class DashboardGoalsCard extends ConsumerWidget {
  /// Creates the card.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final goalsAsync = ref.watch(activeGoalsProvider);
    return goalsAsync.when(
      data: (goals) {
        if (goals.isEmpty) {
          return _EmptyGoalsCard(l10n: l10n, theme: theme);
        }
        final top = goals.reduce(
          (a, b) =>
              goalProgressBasisPoints(
                    savedMinor: a.savedMinor,
                    targetMinor: a.goal.targetAmountMinor,
                  ) >=
                  goalProgressBasisPoints(
                    savedMinor: b.savedMinor,
                    targetMinor: b.goal.targetAmountMinor,
                  )
              ? a
              : b,
        );
        final goal = top.goal;
        final color = goalColor(goal);
        final progressBps = goalProgressBasisPoints(
          savedMinor: top.savedMinor,
          targetMinor: goal.targetAmountMinor,
        );
        return Card(
          key: const Key('dashGoalsCard'),
          margin: const EdgeInsets.all(AppSpacing.md),
          child: InkWell(
            key: const Key('dashGoalsCardTap'),
            onTap: () => context.go('/goals'),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l10n.dashGoalsTitle, style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      GoalProgressRing(
                        progressBasisPoints: progressBps,
                        color: color,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              goal.name,
                              style: theme.textTheme.titleSmall,
                              overflow: TextOverflow.ellipsis,
                            ),
                            GoalSavedOfTarget(
                              savedMinor: top.savedMinor,
                              targetMinor: goal.targetAmountMinor,
                              currencyCode: goal.currencyCode,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        key: const Key('dashGoalsViewAll'),
                        onPressed: () => context.go('/goals'),
                        child: Text(l10n.dashGoalsViewAll),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
    );
  }
}

/// Empty state: CTA opens the goal editor.
class _EmptyGoalsCard extends StatelessWidget {
  const new({required this.l10n, required this.theme});

  final AppLocalizations l10n;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Card(
      key: const Key('dashGoalsEmpty'),
      margin: const EdgeInsets.all(AppSpacing.md),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Expanded(
              child: Text(
                l10n.dashGoalsEmpty,
                style: theme.textTheme.titleSmall,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            FilledButton.tonal(
              key: const Key('dashGoalsCreateCta'),
              onPressed: () => unawaited(
                showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => const GoalEditorSheet(),
                ),
              ),
              child: Text(l10n.dashGoalsCreate),
            ),
          ],
        ),
      ),
    );
  }
}
