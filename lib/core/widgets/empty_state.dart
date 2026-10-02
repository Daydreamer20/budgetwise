import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:flutter/material.dart';

/// Shared polished empty state: an illustration-style icon, a title, a
/// one-line body, and an optional CTA button.
///
/// Screens keep their own bespoke empty states only when they need
/// custom layout beyond this (dashboard states, chart empties); every
/// other empty list uses this widget so the app's empty states stay
/// visually consistent.
class EmptyState extends StatelessWidget {
  /// Creates the empty state.
  ///
  /// [actionLabel] and [onAction] must be provided together: an action
  /// button is only rendered when both are non-null.
  const new({
    required this.icon,
    required this.title,
    required this.body,
    this.actionLabel,
    this.onAction,
    this.actionKey,
    super.key,
  }) : assert(
         (actionLabel == null) == (onAction == null),
         'actionLabel and onAction must be provided together',
       );

  /// Illustration-style icon shown above the title.
  final IconData icon;

  /// The (already localized) title.
  final String title;

  /// The (already localized) one-line body.
  final String body;

  /// Label of the optional CTA button (already localized).
  final String? actionLabel;

  /// Called when the CTA button is tapped.
  final VoidCallback? onAction;

  /// Key of the CTA button, for tests.
  final Key? actionKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 64, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(height: AppSpacing.md),
            Text(
              title,
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              body,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: AppSpacing.md),
              FilledButton(
                key: actionKey,
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
