import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Simple placeholder body for screens not yet implemented.
///
/// Shows a centered icon + title so the router shell can be navigated
/// during Phase 0. Real content lands in later phases.
class PlaceholderScreen extends StatelessWidget {
  /// Creates a placeholder with the given [title] and [icon].
  const new({required this.title, required this.icon, super.key});

  /// Title displayed in the app bar and body.
  final String title;

  /// Icon displayed above the title.
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: AppSpacing.xxl,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(title, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.placeholderComingSoon,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
