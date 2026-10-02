import 'dart:async';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/money/money.dart';
import 'package:budgetwise/core/money/money_format.dart';
import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/core/widgets/money_text.dart';
import 'package:budgetwise/core/widgets/responsive.dart';
import 'package:budgetwise/features/accounts/data/accounts_providers.dart';
import 'package:budgetwise/features/import_export/presentation/transaction_export_button.dart';
import 'package:budgetwise/features/security/data/privacy_providers.dart';
import 'package:budgetwise/features/setup/data/setup_providers.dart';
import 'package:budgetwise/features/transactions/data/transaction_list_providers.dart';
import 'package:budgetwise/features/transactions/data/transactions_providers.dart';
import 'package:budgetwise/features/transactions/domain/transaction_groups.dart';
import 'package:budgetwise/features/transactions/presentation/quick_add_sheet.dart';
import 'package:budgetwise/features/transactions/presentation/transaction_detail.dart';
import 'package:budgetwise/features/transactions/presentation/transaction_tile.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

/// Day-grouped transaction list with a month header.
///
/// Transactions stream in reactively (adds/edits/deletes appear without a
/// restart). Older months load on demand via the "Load older" button, so
/// the whole table is never pulled at once.
///
/// On wide screens (see [isTwoPane]) the list takes the left pane and the
/// selected transaction's detail renders in the right pane; tapping a row
/// selects it instead of opening a sheet.
class TransactionsScreen extends ConsumerWidget {
  /// Creates the transaction list screen.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final paged = ref.watch(pagedTransactionsProvider);
    final twoPane = isTwoPane(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.navTransactions),
        actions: const [TransactionExportButton()],
      ),
      body: paged.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(l10n.txLoadFailed)),
        data: (_) => twoPane ? const _TwoPaneBody() : const _ListBody(),
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: l10n.txAddTransaction,
        onPressed: () => unawaited(
          showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            builder: (_) => const QuickAddSheet(),
          ),
        ),
        child: const Icon(Icons.add),
      ),
    );
  }
}

/// Wide-screen layout: the day-grouped list on the left, the selected
/// transaction's detail (or an empty state) on the right.
class _TwoPaneBody extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    return const Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(flex: 5, child: _ListBody()),
        VerticalDivider(width: 1),
        Expanded(flex: 4, child: _DetailPane()),
      ],
    );
  }
}

/// Right pane of the two-pane layout: the selected transaction's detail,
/// or a placeholder when nothing is selected.
class _DetailPane extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedId = ref.watch(selectedTransactionIdProvider);
    if (selectedId == null) return const _NoSelectionState();
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: TransactionDetail(
        transactionId: selectedId,
        onDeleted: () =>
            ref.read(selectedTransactionIdProvider.notifier).state = null,
      ),
    );
  }
}

/// Placeholder shown in the right pane before anything is selected.
class _NoSelectionState extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.touch_app_outlined,
              size: 64,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(l10n.txNoSelectionTitle, style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.txNoSelectionBody,
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _ListBody extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = ref.watch(dayGroupsProvider);
    return Column(
      children: [
        const _MonthHeader(),
        Expanded(
          child: groups.isEmpty
              ? _EmptyState(onAdd: () => _openQuickAdd(context))
              : _GroupsList(groups: groups),
        ),
      ],
    );
  }

  void _openQuickAdd(BuildContext context) {
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => const QuickAddSheet(),
      ),
    );
  }
}

class _GroupsList extends ConsumerWidget {
  const new({required this.groups});

  final List<DayGroup> groups;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accountsById = {
      for (final a in ref.watch(accountsStreamProvider).value ?? <Account>[])
        a.id: a,
    };
    final categoriesById = {
      for (final c
          in ref.watch(categoriesStreamProvider(CategoryKind.expense)).value ??
              <Category>[])
        c.id: c,
      for (final c
          in ref.watch(categoriesStreamProvider(CategoryKind.income)).value ??
              <Category>[])
        c.id: c,
    };
    // On wide screens a tap selects the row for the right pane instead of
    // opening the detail sheet.
    final twoPane = isTwoPane(context);
    final selectedId = twoPane
        ? ref.watch(selectedTransactionIdProvider)
        : null;
    // Flattened lazily-built rows: the loaded months are already paginated
    // by [LoadedMonths], but a single heavy month (e.g. a large import) can
    // hold thousands of transactions — building every tile eagerly janks
    // the first frame, so rows build on demand via the builder.
    final entries = <_ListEntry>[
      for (final group in groups) ...[
        _DayHeaderEntry(group),
        for (final transaction in group.transactions)
          _TransactionEntry(transaction),
      ],
      const _LoadOlderEntry(),
    ];
    return ListView.builder(
      itemCount: entries.length,
      itemBuilder: (context, index) {
        switch (entries[index]) {
          case _DayHeaderEntry(:final group):
            return _DayHeader(group: group);
          case _TransactionEntry(:final transaction):
            return TransactionTile(
              transaction: transaction,
              accountsById: accountsById,
              categoriesById: categoriesById,
              selected: twoPane && transaction.id == selectedId,
              onTap: twoPane
                  ? () =>
                        ref.read(selectedTransactionIdProvider.notifier).state =
                            transaction.id
                  : null,
            );
          case _LoadOlderEntry():
            return const _LoadOlderButton();
        }
      },
    );
  }
}

/// One lazily-built row of the transaction list.
sealed class _ListEntry {
  const new();
}

/// A day-group header row.
final class _DayHeaderEntry extends _ListEntry {
  const new(this.group);

  final DayGroup group;
}

/// A single transaction tile row.
final class _TransactionEntry extends _ListEntry {
  const new(this.transaction);

  final Transaction transaction;
}

/// The trailing "load older" button.
final class _LoadOlderEntry extends _ListEntry {
  const new();
}

/// Sticky-style month header: month switcher plus per-currency totals.
///
/// Totals exclude transfers (neither income nor expense); net is
/// income minus expenses.
class _MonthHeader extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final periods = ref.watch(loadedMonthsProvider);
    final period = periods.first;
    final monthStartDay = ref.watch(monthStartDayProvider).value ?? 1;
    final totals = ref.watch(currentMonthTotalsProvider);
    final notifier = ref.read(loadedMonthsProvider.notifier);
    final canGoNext = !period.contains(DateTime.now());

    final currencyCodes = totals.keys.toList()..sort();
    return Card(
      margin: const EdgeInsets.all(AppSpacing.md),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  key: const Key('monthPrevious'),
                  tooltip: l10n.txPreviousMonth,
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => notifier.showMonth(
                    previousMonthlyPeriod(period, monthStartDay: monthStartDay),
                  ),
                ),
                Text(
                  key: const Key('monthLabel'),
                  DateFormat.yMMM(localeTag).format(period.start),
                  style: theme.textTheme.titleMedium,
                ),
                IconButton(
                  key: const Key('monthNext'),
                  tooltip: l10n.txNextMonth,
                  icon: const Icon(Icons.chevron_right),
                  onPressed: canGoNext
                      ? () => notifier.showMonth(
                          nextMonthlyPeriod(
                            period,
                            monthStartDay: monthStartDay,
                          ),
                        )
                      : null,
                ),
              ],
            ),
            for (final code in currencyCodes)
              _TotalsBlock(totals: totals[code]!, currencyCode: code),
          ],
        ),
      ),
    );
  }
}

class _TotalsBlock extends StatelessWidget {
  const new({required this.totals, required this.currencyCode});

  final SignedTotals totals;
  final String currencyCode;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    Widget amount(int minor, {required Color color, bool signed = false}) =>
        MoneyText(
          minorUnits: minor,
          currencyCode: currencyCode,
          signed: signed,
          style: theme.textTheme.bodyMedium?.copyWith(color: color),
        );
    Widget row(String kind, String label, Widget value) => Padding(
      key: Key('monthTotal-$kind-$currencyCode'),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: theme.textTheme.bodyMedium),
          value,
        ],
      ),
    );
    final net = totals.netMinor;
    return Column(
      children: [
        const Divider(),
        row(
          'income',
          l10n.txMonthIncome,
          amount(totals.incomeMinor, color: theme.colorScheme.primary),
        ),
        row(
          'expenses',
          l10n.txMonthExpenses,
          amount(totals.expenseMinor, color: theme.colorScheme.error),
        ),
        row(
          'net',
          l10n.txMonthNet,
          amount(
            net,
            signed: true,
            color: net < 0
                ? theme.colorScheme.error
                : theme.colorScheme.primary,
          ),
        ),
      ],
    );
  }
}

/// Day section header: date label plus the day's net total.
class _DayHeader extends ConsumerWidget {
  const new({required this.group});

  final DayGroup group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final privacyMode = ref.watch(privacyModeProvider).value ?? false;
    final today = dateOnly(DateTime.now());
    final label = group.date == today
        ? l10n.txToday
        : group.date == dayBefore(today)
        ? l10n.txYesterday
        : DateFormat.yMMMd(localeTag).format(group.date);
    final codes = group.totals.keys.toList()..sort();
    final netText = codes.isEmpty
        ? ''
        : privacyMode
        ? privacyMaskedAmount
        : codes
              .map(
                (c) => formatMoney(
                  Money(minorUnits: group.totals[c]!.netMinor, currencyCode: c),
                  locale: localeTag,
                ),
              )
              .join(' · ');
    return Container(
      key: Key(
        'dayHeader-${group.date.year.toString().padLeft(4, '0')}-'
        '${group.date.month.toString().padLeft(2, '0')}-'
        '${group.date.day.toString().padLeft(2, '0')}',
      ),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: theme.textTheme.titleSmall),
          if (netText.isNotEmpty)
            Text(netText, style: theme.textTheme.titleSmall),
        ],
      ),
    );
  }
}

/// Appends the previous month to the loaded range.
class _LoadOlderButton extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: OutlinedButton(
        key: const Key('loadOlderButton'),
        onPressed: () => ref.read(loadedMonthsProvider.notifier).loadOlder(),
        child: Text(l10n.txLoadOlder),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const new({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 64,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(l10n.txEmptyTitle, style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.txEmptyBody,
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.md),
            FilledButton(
              key: const Key('emptyAddButton'),
              onPressed: onAdd,
              child: Text(l10n.txAddTransaction),
            ),
          ],
        ),
      ),
    );
  }
}
