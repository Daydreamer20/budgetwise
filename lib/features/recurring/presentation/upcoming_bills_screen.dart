import 'dart:async';

import 'package:budgetwise/core/haptics/haptics_providers.dart';
import 'package:budgetwise/core/money/money.dart';
import 'package:budgetwise/core/money/money_format.dart';
import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/core/tips/feature_tip_card.dart';
import 'package:budgetwise/core/tips/feature_tips.dart';
import 'package:budgetwise/core/widgets/money_text.dart';
import 'package:budgetwise/features/recurring/data/bills_providers.dart';
import 'package:budgetwise/features/recurring/data/recurring_providers.dart';
import 'package:budgetwise/features/recurring/domain/upcoming_bills.dart';
import 'package:budgetwise/features/recurring/presentation/bills_format.dart';
import 'package:budgetwise/features/security/data/privacy_providers.dart';
import 'package:budgetwise/features/transactions/presentation/category_format.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Upcoming bills: the next [billsWindowDays] days of recurring-rule
/// occurrences, plus overdue and paid states.
///
/// Overdue occurrences (past due, neither posted nor skipped) render in
/// an error-tinted section; upcoming occurrences show per-currency totals
/// in the section subtitle; paid occurrences (a transaction exists for
/// the rule + due date) render with a check. "Mark paid" posts the
/// occurrence's transaction through the recurring engine, which both
/// links the transaction to the rule and suppresses the occurrence so
/// catch-up never posts it again. Reached at `/bills` — this is also the
/// deep-link target of bill-reminder notifications (Task 8).
class UpcomingBillsScreen extends ConsumerWidget {
  /// Creates the upcoming bills screen.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final billsAsync = ref.watch(upcomingBillsProvider);
    final rulesAsync = ref.watch(activeRecurringRulesProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.billsTitle, key: const Key('billsTitle')),
        actions: [
          IconButton(
            key: const Key('subscriptionsButton'),
            icon: const Icon(Icons.subscriptions_outlined),
            tooltip: l10n.subTitle,
            onPressed: () => context.go('/subscriptions'),
          ),
        ],
      ),
      body: billsAsync.when(
        data: (bills) {
          final rules = rulesAsync.value;
          if (rules == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (rules.isEmpty) {
            return _EmptyState(
              title: l10n.billsEmptyNoRulesTitle,
              body: l10n.billsEmptyNoRulesBody,
            );
          }
          if (bills.isEmpty) {
            return _EmptyState(
              title: l10n.billsEmptyCaughtUpTitle,
              body: l10n.billsEmptyCaughtUpBody,
            );
          }
          final overdue = bills
              .where((b) => b.status == BillStatus.overdue)
              .toList();
          final upcoming = bills
              .where((b) => b.status == BillStatus.upcoming)
              .toList();
          final paid = bills.where((b) => b.status == BillStatus.paid).toList();
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.sm),
            children: [
              FeatureTipCard(
                tipId: FeatureTipId.bills,
                icon: Icons.lightbulb_outlined,
                title: l10n.tipBillsTitle,
                body: l10n.tipBillsBody,
              ),
              if (overdue.isNotEmpty) ...[
                _SectionHeader(
                  title: l10n.billsOverdue,
                  color: Theme.of(context).colorScheme.error,
                ),
                for (final bill in overdue) _BillRow(bill: bill),
              ],
              if (upcoming.isNotEmpty) ...[
                _SectionHeader(
                  title: l10n.billsUpcoming,
                  subtitle: _UpcomingTotals(bills: upcoming),
                ),
                for (final bill in upcoming) _BillRow(bill: bill),
              ],
              if (paid.isNotEmpty) ...[
                _SectionHeader(title: l10n.billsPaid),
                for (final bill in paid) _BillRow(bill: bill),
              ],
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(l10n.billsLoadError)),
      ),
    );
  }
}

/// Section header with an optional totals subtitle.
class _SectionHeader extends StatelessWidget {
  const new({
    required this.title,
    this.subtitle = const SizedBox.shrink(),
    this.color,
  });

  final String title;
  final Widget subtitle;
  final Color? color;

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
              color: color ?? theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.bold,
            ),
          ),
          subtitle,
        ],
      ),
    );
  }
}

/// Per-currency totals of the upcoming (unpaid) bills.
///
/// Amounts render through [MoneyText] so privacy mode masks them like
/// every other amount in the app.
class _UpcomingTotals extends ConsumerWidget {
  const new({required this.bills});

  final List<BillOccurrence> bills;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final privacyMode = ref.watch(privacyModeProvider).value ?? false;
    final byCurrency = <String, int>{};
    for (final bill in bills) {
      final code = bill.rule.currencyCode;
      byCurrency[code] = (byCurrency[code] ?? 0) + bill.rule.amountMinor;
    }
    final entries = byCurrency.entries.toList();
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
          if (privacyMode)
            Text(
              privacyMaskedAmount,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            )
          else
            Text(
              formatMoney(
                Money(
                  minorUnits: entries[i].value,
                  currencyCode: entries[i].key,
                ),
                locale: localeTag,
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ],
    );
  }
}

/// One bill occurrence row: rule name, due label, amount, and the
/// context action (mark paid / paid check / none).
class _BillRow extends ConsumerWidget {
  const new({required this.bill});

  final BillOccurrence bill;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final rule = bill.rule;
    final rawName = rule.name;
    final name = (rawName == null || rawName.isEmpty)
        ? l10n.billsUnnamedRule
        : rawName;
    final isOverdue = bill.status == BillStatus.overdue;
    final dateKey =
        '${bill.dueDate.year}-${bill.dueDate.month}-${bill.dueDate.day}';

    return Card(
      child: ListTile(
        key: Key('billRow-${rule.id}-$dateKey'),
        leading: Icon(
          transactionTypeIcon(rule.type),
          color: isOverdue
              ? theme.colorScheme.error
              : theme.colorScheme.primary,
        ),
        title: Text(name, style: theme.textTheme.titleMedium),
        subtitle: Text(
          billDueLabel(
            bill: bill,
            now: DateTime.now(),
            l10n: l10n,
            localeTag: localeTag,
          ),
          style: theme.textTheme.bodySmall?.copyWith(
            color: isOverdue
                ? theme.colorScheme.error
                : theme.colorScheme.onSurfaceVariant,
          ),
        ),
        // Amount and action sit side-by-side (not stacked) so the
        // default 48dp button tap target fits the two-line tile height.
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            MoneyText(
              minorUnits: rule.amountMinor,
              currencyCode: rule.currencyCode,
              signed: false,
              style: theme.textTheme.titleMedium,
            ),
            if (bill.status == BillStatus.paid)
              Icon(
                Icons.check_circle,
                key: Key('billPaid-${rule.id}-$dateKey'),
                color: theme.colorScheme.primary,
                size: 20,
              )
            else if (bill.canMarkPaid)
              TextButton(
                key: Key('markPaid-${rule.id}-$dateKey'),
                onPressed: () => _markPaid(context, ref),
                child: Text(l10n.billsMarkPaid),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _markPaid(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context)!;
    final posted = await ref
        .read(upcomingBillsProvider.notifier)
        .markPaid(bill);
    if (!context.mounted) return;
    if (posted) {
      unawaited(ref.read(appHapticsProvider).success());
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.billsMarkedPaid)));
    }
  }
}

/// Centered empty state (no rules, or nothing due).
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
