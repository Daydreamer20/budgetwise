import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Placeholder for the dashboard tab.
///
/// Real month-overview content lands in Phase 1, Task 7. Until then it
/// hosts the entry point to the accounts feature (Phase 1, Task 3).
class DashboardScreen extends StatelessWidget {
  /// Creates the dashboard placeholder.
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.navDashboard)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.dashboard_outlined,
                size: AppSpacing.xxl,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                l10n.navDashboard,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                l10n.placeholderComingSoon,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton.tonal(
                onPressed: () => context.go('/accounts'),
                child: Text(l10n.accountsManage),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
