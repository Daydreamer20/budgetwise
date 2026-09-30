import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Placeholder for the quick-add sheet (Phase 0, Task 5).
///
/// Opened by the center ＋ button in the bottom nav. The real quick-add
/// form lands in Phase 2.
class QuickAddSheet extends StatelessWidget {
  /// Creates the quick-add placeholder sheet.
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.quickAddTitle, style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.quickAddBody,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.quickAddClose),
            ),
          ],
        ),
      ),
    );
  }
}
