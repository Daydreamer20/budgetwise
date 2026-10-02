import 'package:budgetwise/core/widgets/empty_state.dart';
import 'package:budgetwise/features/budgets/data/budgets_providers.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Archived budgets list: read-only rows with an unarchive action.
///
/// Reached at `/budgets/archived`.
class ArchivedBudgetsScreen extends ConsumerWidget {
  /// Creates the archived list.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final archivedAsync = ref.watch(archivedBudgetsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.budgetArchived)),
      body: archivedAsync.when(
        data: (budgets) {
          if (budgets.isEmpty) {
            return EmptyState(
              icon: Icons.archive_outlined,
              title: l10n.budgetArchivedEmpty,
              body: l10n.budgetArchivedEmptyBody,
            );
          }
          return ListView.builder(
            itemCount: budgets.length,
            itemBuilder: (context, index) {
              final budget = budgets[index];
              return ListTile(
                key: Key('archivedBudget-${budget.id}'),
                title: Text(budget.name ?? l10n.budgetUnnamed),
                subtitle: Text(budget.currencyCode),
                trailing: IconButton(
                  key: Key('unarchiveBudget-${budget.id}'),
                  icon: const Icon(Icons.unarchive_outlined),
                  tooltip: l10n.budgetUnarchive,
                  onPressed: () => ref
                      .read(budgetServiceProvider)
                      .setBudgetArchived(budget.id, archived: false),
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(l10n.budgetLoadError)),
      ),
    );
  }
}
