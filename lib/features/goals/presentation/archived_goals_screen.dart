import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/core/widgets/empty_state.dart';
import 'package:budgetwise/features/goals/data/goals_providers.dart';
import 'package:budgetwise/features/goals/presentation/goal_amount_text.dart';
import 'package:budgetwise/features/goals/presentation/goal_format.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Archived goals list: read-only rows with an unarchive action.
///
/// Reached at `/goals/archived`.
class ArchivedGoalsScreen extends ConsumerWidget {
  /// Creates the archived list.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final archivedAsync = ref.watch(archivedGoalsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.goalArchived)),
      body: archivedAsync.when(
        data: (goals) {
          if (goals.isEmpty) {
            return EmptyState(
              icon: Icons.archive_outlined,
              title: l10n.goalArchivedEmpty,
              body: l10n.goalArchivedEmptyBody,
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(AppSpacing.sm),
            itemCount: goals.length,
            itemBuilder: (context, index) {
              final entry = goals[index];
              final goal = entry.goal;
              final color = goalColor(goal);
              return Card(
                child: ListTile(
                  key: Key('archivedGoal-${goal.id}'),
                  leading: CircleAvatar(
                    backgroundColor: color.withValues(alpha: 0.15),
                    child: Icon(goalIconData(goal), color: color),
                  ),
                  title: Text(goal.name),
                  subtitle: GoalSavedOfTarget(
                    savedMinor: entry.savedMinor,
                    targetMinor: goal.targetAmountMinor,
                    currencyCode: goal.currencyCode,
                  ),
                  trailing: IconButton(
                    key: Key('unarchiveGoal-${goal.id}'),
                    icon: const Icon(Icons.unarchive_outlined),
                    tooltip: l10n.goalUnarchive,
                    onPressed: () => ref
                        .read(goalsServiceProvider)
                        .setGoalArchived(goal.id, archived: false),
                  ),
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(l10n.goalLoadFailed)),
      ),
    );
  }
}
