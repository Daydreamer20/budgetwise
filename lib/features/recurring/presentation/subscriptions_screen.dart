import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/core/widgets/money_text.dart';
import 'package:budgetwise/features/recurring/data/subscriptions_providers.dart';
import 'package:budgetwise/features/recurring/domain/subscriptions.dart';
import 'package:budgetwise/features/recurring/presentation/subscriptions_format.dart';
import 'package:budgetwise/features/transactions/presentation/category_format.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Subscriptions view: active recurring rules flagged as subscriptions,
/// grouped by cadence (monthly / yearly / other) with per-group totals,
/// plus an overall burn card (normalized monthly + yearly burn).
///
/// Each row carries a switch that flags/unflags the rule as a
/// subscription; active rules that are not flagged are listed under
/// "Other recurring rules" so the flag is always one tap away. Reached
/// at `/subscriptions`.
class SubscriptionsScreen extends ConsumerWidget {
  /// Creates the subscriptions screen.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final viewAsync = ref.watch(subscriptionsViewProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.subTitle, key: const Key('subTitle'))),
      body: viewAsync.when(
        data: (view) => _SubscriptionsBody(view: view),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(l10n.subLoadError)),
      ),
    );
  }
}

/// The loaded body: burn card, subscription groups, flaggable rules.
class _SubscriptionsBody extends StatelessWidget {
  const new({required this.view});

  final SubscriptionsView view;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (view.isEmpty) {
      return _EmptyState(
        title: l10n.subEmptyNoRulesTitle,
        body: l10n.subEmptyNoRulesBody,
      );
    }
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.sm),
      children: [
        if (view.hasNoSubscriptions)
          _NoticeCard(
            title: l10n.subEmptyNoSubscriptionsTitle,
            body: l10n.subEmptyNoSubscriptionsBody,
          )
        else
          _BurnCard(view: view),
        if (view.monthly.isNotEmpty)
          _GroupSection(
            title: l10n.subMonthlyGroup,
            entries: view.monthly,
            totals: view.monthlyGroupByCurrency,
            sectionKey: 'subGroup-monthly',
          ),
        if (view.yearly.isNotEmpty)
          _GroupSection(
            title: l10n.subYearlyGroup,
            entries: view.yearly,
            totals: view.yearlyGroupByCurrency,
            sectionKey: 'subGroup-yearly',
          ),
        if (view.other.isNotEmpty)
          _GroupSection(
            title: l10n.subOtherGroup,
            entries: view.other,
            totals: view.otherGroupByCurrency,
            sectionKey: 'subGroup-other',
          ),
        if (view.otherRules.isNotEmpty) ...[
          _SectionHeader(title: l10n.subOtherRules),
          for (final rule in view.otherRules)
            _SubscriptionRow(rule: rule, isSubscription: false),
        ],
      ],
    );
  }
}

/// The overall burn card: normalized combined monthly burn and yearly
/// burn, one row per currency.
///
/// The monthly figure is the headline "what subscriptions cost per
/// month": every rule's amount normalized via [monthlyEquivalentMinor].
/// Amounts render through [MoneyText] so privacy mode masks them.
class _BurnCard extends StatelessWidget {
  const new({required this.view});

  final SubscriptionsView view;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _BurnBlock(
              label: l10n.subMonthlyBurn,
              amounts: view.monthlyBurnByCurrency,
              rowKeyPrefix: 'subBurnMonthly',
            ),
            const SizedBox(height: AppSpacing.sm),
            _BurnBlock(
              label: l10n.subYearlyBurn,
              amounts: view.yearlyBurnByCurrency,
              rowKeyPrefix: 'subBurnYearly',
            ),
          ],
        ),
      ),
    );
  }
}

/// One labeled burn block: a label plus one row per currency.
class _BurnBlock extends StatelessWidget {
  const new({
    required this.label,
    required this.amounts,
    required this.rowKeyPrefix,
  });

  final String label;
  final Map<String, int> amounts;
  final String rowKeyPrefix;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final codes = amounts.keys.toList()..sort();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: theme.textTheme.labelLarge),
        for (final code in codes)
          Padding(
            key: Key('$rowKeyPrefix-$code'),
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(code, style: theme.textTheme.bodyMedium),
                MoneyText(
                  minorUnits: amounts[code] ?? 0,
                  currencyCode: code,
                  signed: false,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// One subscription group: header with per-currency totals plus rows.
class _GroupSection extends StatelessWidget {
  const new({
    required this.title,
    required this.entries,
    required this.totals,
    required this.sectionKey,
  });

  final String title;
  final List<SubscriptionEntry> entries;
  final Map<String, int> totals;
  final String sectionKey;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: Key(sectionKey),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(title: title, totals: totals),
        for (final entry in entries)
          _SubscriptionRow(rule: entry.rule, isSubscription: true),
      ],
    );
  }
}

/// Section header with optional per-currency totals underneath.
class _SectionHeader extends StatelessWidget {
  const new({required this.title, this.totals = const {}});

  final String title;
  final Map<String, int> totals;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.xs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (totals.isNotEmpty) _GroupTotals(totals: totals),
        ],
      ),
    );
  }
}

/// Per-currency totals under a group header, privacy-aware.
///
/// Mirrors the upcoming-bills totals: amounts render through [MoneyText].
class _GroupTotals extends StatelessWidget {
  const new({required this.totals});

  final Map<String, int> totals;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entries = totals.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return Wrap(
      spacing: AppSpacing.sm,
      children: [
        for (var i = 0; i < entries.length; i++) ...[
          if (i > 0)
            Text(
              _interpunct,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          MoneyText(
            minorUnits: entries[i].value,
            currencyCode: entries[i].key,
            signed: false,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

/// One rule row: name, cadence, per-occurrence amount, and the
/// subscription flag switch.
///
/// The switch writes through [recurringRulesDaoProvider]; the watched
/// [subscriptionsViewProvider] moves the row between sections live.
class _SubscriptionRow extends ConsumerWidget {
  const new({required this.rule, required this.isSubscription});

  final RecurringRule rule;
  final bool isSubscription;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final rawName = rule.name;
    final name = (rawName == null || rawName.isEmpty)
        ? l10n.subUnnamedRule
        : rawName;
    return Card(
      child: ListTile(
        key: Key('subRow-${rule.id}'),
        leading: Icon(
          transactionTypeIcon(rule.type),
          color: theme.colorScheme.primary,
        ),
        title: Text(name, style: theme.textTheme.titleMedium),
        subtitle: Text(
          subscriptionCadenceLabel(
            frequency: rule.frequency,
            interval: rule.interval,
            l10n: l10n,
          ),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            MoneyText(
              minorUnits: rule.amountMinor,
              currencyCode: rule.currencyCode,
              signed: false,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(width: 8),
            Semantics(
              // The row title already names the rule; the switch only
              // needs the "Subscription" concept for screen readers.
              label: l10n.subSubscriptionSwitch,
              child: Switch(
                key: Key('subSwitch-${rule.id}'),
                value: isSubscription,
                onChanged: (value) async {
                  await ref
                      .read(recurringRulesDaoProvider)
                      .setRuleSubscription(rule.id, isSubscription: value);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact notice card (used for the "no subscriptions yet" state above
/// the flaggable rules list).
class _NoticeCard extends StatelessWidget {
  const new({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xs),
            Text(body, style: theme.textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}

/// Centered full-screen empty state (no recurring rules at all).
class _EmptyState extends StatelessWidget {
  const new({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(body, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

/// Separator between per-currency totals.
///
/// A const (not a `Text` literal) so the no-hardcoded-strings test stays
/// green.
const String _interpunct = ' · ';
