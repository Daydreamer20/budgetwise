import 'dart:async';

import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/core/widgets/money_text.dart';
import 'package:budgetwise/features/debts/data/debts_providers.dart';
import 'package:budgetwise/features/debts/domain/debt_summary.dart';
import 'package:budgetwise/features/debts/presentation/debt_editor_sheet.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Compact debts card for the dashboard.
///
/// Shows per-currency outstanding totals — money lent out (owed to the
/// user) and money borrowed (owed by the user) — over open debts only.
/// Tapping the card opens the debts screen; the empty state offers a
/// record-a-debt CTA. While debts are still loading the section renders
/// nothing.
class DashboardDebtsCard extends ConsumerWidget {
  /// Creates the card.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final openAsync = ref.watch(openDebtsProvider);
    return openAsync.when(
      data: (open) {
        final summary = summarizeDebtsOutstanding(open);
        if (summary.isEmpty) {
          return _EmptyDebtsCard(l10n: l10n, theme: theme);
        }
        final codes = summary.keys.toList()..sort();
        return Card(
          key: const Key('dashDebtsCard'),
          margin: const EdgeInsets.all(AppSpacing.md),
          child: InkWell(
            key: const Key('dashDebtsCardTap'),
            onTap: () => context.go('/debts'),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.dashDebtsTitle,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      TextButton(
                        key: const Key('dashDebtsViewAll'),
                        onPressed: () => context.go('/debts'),
                        child: Text(l10n.dashDebtsViewAll),
                      ),
                    ],
                  ),
                  for (final code in codes)
                    _CurrencyBlock(
                      outstanding: summary[code]!,
                      currencyCode: code,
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

/// One currency block: the currency code plus lent/borrowed outstanding
/// rows, following the dashboard summary card's multi-currency pattern.
class _CurrencyBlock extends StatelessWidget {
  const new({required this.outstanding, required this.currencyCode});

  final DebtOutstanding outstanding;
  final String currencyCode;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    Widget row(String kind, String label, int minorUnits) => Padding(
      key: Key('dashDebt-$kind-$currencyCode'),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: theme.textTheme.bodyMedium),
          MoneyText(
            minorUnits: minorUnits,
            currencyCode: currencyCode,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(),
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(currencyCode, style: theme.textTheme.labelLarge),
        ),
        row('lent', l10n.dashDebtsLent, outstanding.lentMinor),
        row('borrowed', l10n.dashDebtsBorrowed, outstanding.borrowedMinor),
      ],
    );
  }
}

/// Empty state: CTA opens the debt editor.
class _EmptyDebtsCard extends StatelessWidget {
  const new({required this.l10n, required this.theme});

  final AppLocalizations l10n;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Card(
      key: const Key('dashDebtsEmpty'),
      margin: const EdgeInsets.all(AppSpacing.md),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Expanded(
              child: Text(
                l10n.dashDebtsEmpty,
                style: theme.textTheme.titleSmall,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            FilledButton.tonal(
              key: const Key('dashDebtsCreateCta'),
              onPressed: () => unawaited(
                showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => const DebtEditorSheet(),
                ),
              ),
              child: Text(l10n.dashDebtsCreate),
            ),
          ],
        ),
      ),
    );
  }
}
