import 'dart:async';

import 'package:budgetwise/core/database/daos/debts_dao.dart';
import 'package:budgetwise/core/database/tables/debts.dart';
import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/core/widgets/money_text.dart';
import 'package:budgetwise/features/debts/data/debts_providers.dart';
import 'package:budgetwise/features/debts/domain/debt_overdue.dart';
import 'package:budgetwise/features/debts/presentation/debt_editor_sheet.dart';
import 'package:budgetwise/features/debts/presentation/debt_format.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Person debts ledger.
///
/// Open debts render in two sections — overdue (error-tinted, overdue
/// first) then the rest — with a direction filter (all / lent /
/// borrowed); closed debts live behind the status segmented control.
/// Each row shows the counterparty, direction, remaining/principal, and
/// the due label. Reached at `/debts`.
class DebtsScreen extends ConsumerStatefulWidget {
  /// Creates the debts list.
  const new({super.key});

  @override
  ConsumerState<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends ConsumerState<DebtsScreen> {
  var _showClosed = false;
  DebtDirection? _directionFilter;

  void _openEditor(BuildContext context) {
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => const DebtEditorSheet(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final debtsAsync = ref.watch(
      _showClosed ? closedDebtsProvider : openDebtsProvider,
    );
    return Scaffold(
      appBar: AppBar(title: Text(l10n.debtTitle, key: const Key('debtsTitle'))),
      floatingActionButton: FloatingActionButton(
        key: const Key('addDebtButton'),
        tooltip: l10n.debtAdd,
        onPressed: () => _openEditor(context),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.xs,
            ),
            child: Row(
              children: [
                Expanded(
                  child: SegmentedButton<bool>(
                    key: const Key('debtStatusFilter'),
                    segments: [
                      ButtonSegment(
                        value: false,
                        label: Text(l10n.debtFilterOpen),
                      ),
                      ButtonSegment(
                        value: true,
                        label: Text(l10n.debtFilterClosed),
                      ),
                    ],
                    selected: {_showClosed},
                    onSelectionChanged: (selected) =>
                        setState(() => _showClosed = selected.first),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Row(
              children: [
                ChoiceChip(
                  key: const Key('debtDirectionAll'),
                  label: Text(l10n.debtFilterAll),
                  selected: _directionFilter == null,
                  onSelected: (_) => setState(() => _directionFilter = null),
                ),
                const SizedBox(width: AppSpacing.xs),
                ChoiceChip(
                  key: const Key('debtDirectionLent'),
                  label: Text(l10n.debtFilterLent),
                  selected: _directionFilter == DebtDirection.lent,
                  onSelected: (_) =>
                      setState(() => _directionFilter = DebtDirection.lent),
                ),
                const SizedBox(width: AppSpacing.xs),
                ChoiceChip(
                  key: const Key('debtDirectionBorrowed'),
                  label: Text(l10n.debtFilterBorrowed),
                  selected: _directionFilter == DebtDirection.borrowed,
                  onSelected: (_) =>
                      setState(() => _directionFilter = DebtDirection.borrowed),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Expanded(
            child: debtsAsync.when(
              data: (debts) {
                final filtered = _directionFilter == null
                    ? debts
                    : debts
                          .where((d) => d.debt.direction == _directionFilter)
                          .toList();
                if (filtered.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _showClosed
                                ? l10n.debtClosedEmptyTitle
                                : l10n.debtEmptyTitle,
                            style: Theme.of(context).textTheme.titleMedium,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            _showClosed
                                ? l10n.debtClosedEmptyBody
                                : l10n.debtEmptyBody,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                }
                if (_showClosed) {
                  return ListView.builder(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) =>
                        _DebtRow(entry: filtered[index]),
                  );
                }
                final now = DateTime.now();
                final overdue = filtered
                    .where((d) => isDebtOverdue(d.debt, now: now))
                    .toList();
                final rest = filtered
                    .where((d) => !isDebtOverdue(d.debt, now: now))
                    .toList();
                return ListView(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  children: [
                    if (overdue.isNotEmpty) ...[
                      _SectionHeader(
                        title: l10n.debtOverdue,
                        color: Theme.of(context).colorScheme.error,
                      ),
                      for (final entry in overdue) _DebtRow(entry: entry),
                    ],
                    if (rest.isNotEmpty) ...[
                      if (overdue.isNotEmpty)
                        _SectionHeader(title: l10n.debtFilterOpen),
                      for (final entry in rest) _DebtRow(entry: entry),
                    ],
                  ],
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => Center(child: Text(l10n.debtLoadFailed)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Error-tinted section header, mirroring the bills screen's overdue
/// treatment.
class _SectionHeader extends StatelessWidget {
  const new({required this.title, this.color});

  final String title;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.xs,
      ),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          color: color ?? theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// One debt row: direction icon, counterparty, remaining/principal, due
/// label. Overdue rows tint the due label with the error color. Tapping
/// opens the debt detail screen.
class _DebtRow extends StatelessWidget {
  const new({required this.entry});

  final DebtWithRemaining entry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final theme = Theme.of(context);
    final debt = entry.debt;
    final now = DateTime.now();
    final overdue = isDebtOverdue(debt, now: now);
    final remaining = entry.remainingMinor;

    return Card(
      child: ListTile(
        key: Key('debtRow-${debt.id}'),
        leading: CircleAvatar(
          backgroundColor: theme.colorScheme.primaryContainer.withValues(
            alpha: 0.5,
          ),
          child: Icon(
            debtDirectionIcon(debt.direction),
            color: theme.colorScheme.onPrimaryContainer,
          ),
        ),
        title: Text(debt.counterparty, style: theme.textTheme.titleMedium),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              debtDirectionLabel(debt.direction, l10n),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            Text(
              debtDueLabel(
                debt: debt,
                now: now,
                l10n: l10n,
                localeTag: localeTag,
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: overdue ? theme.colorScheme.error : null,
                fontWeight: overdue ? FontWeight.w600 : null,
              ),
            ),
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            MoneyText(
              minorUnits: remaining,
              currencyCode: debt.currencyCode,
              style: theme.textTheme.titleMedium?.copyWith(
                color: overdue ? theme.colorScheme.error : null,
              ),
            ),
            Text(
              l10n.debtRemaining,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        onTap: () => context.push('/debts/${debt.id}'),
      ),
    );
  }
}
