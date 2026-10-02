import 'dart:async';

import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/core/tips/feature_tips.dart';
import 'package:budgetwise/core/tips/feature_tips_providers.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A non-blocking, dismissible feature-discovery tip card.
///
/// Shows once per [tipId]: while the tip's seen-flag is unset the card
/// renders; dismissing it (or tapping it away) persists the flag so it
/// never appears again. This is deliberately NOT a modal — the tip is
/// informational and must never block the user's flow.
class FeatureTipCard extends ConsumerWidget {
  /// Creates the tip card for [tipId].
  const new({
    required this.tipId,
    required this.icon,
    required this.title,
    required this.body,
    super.key,
  });

  /// The [FeatureTipId] identifying this tip (drives persistence).
  final String tipId;

  /// Leading icon.
  final IconData icon;

  /// The (already localized) title.
  final String title;

  /// The (already localized) one-line body.
  final String body;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visible = ref.watch(tipVisibleProvider(tipId)).value ?? false;
    if (!visible) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Card(
      key: Key('tipCard-$tipId'),
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        0,
      ),
      color: theme.colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.sm,
          AppSpacing.sm,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Icon(icon, color: theme.colorScheme.onSecondaryContainer),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.onSecondaryContainer,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    body,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSecondaryContainer,
                    ),
                  ),
                ],
              ),
            ),
            TextButton(
              key: Key('tipDismiss-$tipId'),
              onPressed: () =>
                  unawaited(ref.read(featureTipsProvider).markSeen(tipId)),
              child: Text(l10n.budgetThresholdDismiss),
            ),
          ],
        ),
      ),
    );
  }
}
