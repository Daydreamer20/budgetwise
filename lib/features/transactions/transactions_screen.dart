import 'dart:async';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/money/money.dart';
import 'package:budgetwise/core/money/money_format.dart';
import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/accounts/data/accounts_providers.dart';
import 'package:budgetwise/features/transactions/data/transaction_list_providers.dart';
import 'package:budgetwise/features/transactions/data/transactions_providers.dart';
import 'package:budgetwise/features/transactions/domain/transaction_groups.dart';
import 'package:budgetwise/features/transactions/presentation/category_format.dart';
import 'package:budgetwise/features/transactions/presentation/quick_add_sheet.dart';
import 'package:budgetwise/features/transactions/presentation/transaction_detail_sheet.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

/// Day-grouped transaction list with a month header.
///
/// Transactions stream in reactively (adds/edits/deletes appear without a
/// restart). Older months load on demand via the "Load older" button, so
/// the whole table is never pulled at once.
class TransactionsScreen extends ConsumerWidget {
  /// Creates the transaction list screen.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final paged = ref.watch(pagedTransactionsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.navTransactions)),
      body: paged.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(l10n.txLoadFailed)),
        data: (_) => const _TransactionListBody(),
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

class _TransactionListBody extends ConsumerWidget {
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
    return ListView(
      children: [
        for (final group in groups) ...[
          _DayHeader(group: group),
          for (final transaction in group.transactions)
            _TransactionTile(
              transaction: transaction,
              accountsById: accountsById,
              categoriesById: categoriesById,
            ),
        ],
        const _LoadOlderButton(),
      ],
    );
  }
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
                  onPressed: () =>
                      notifier.showMonth(previousMonthlyPeriod(period)),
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
                      ? () => notifier.showMonth(nextMonthlyPeriod(period))
                      : null,
                ),
              ],
            ),
            for (final code in currencyCodes)
              _TotalsBlock(
                totals: totals[code]!,
                currencyCode: code,
                localeTag: localeTag,
              ),
          ],
        ),
      ),
    );
  }
}

class _TotalsBlock extends StatelessWidget {
  const new({
    required this.totals,
    required this.currencyCode,
    required this.localeTag,
  });

  final SignedTotals totals;
  final String currencyCode;
  final String localeTag;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    String amount(int minor, {bool signed = false}) => formatMoney(
      Money(
        minorUnits: signed ? minor : minor.abs(),
        currencyCode: currencyCode,
      ),
      locale: localeTag,
    );
    Widget row(String kind, String label, String value, Color color) => Padding(
      key: Key('monthTotal-$kind-$currencyCode'),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: theme.textTheme.bodyMedium),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(color: color),
          ),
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
          amount(totals.incomeMinor),
          theme.colorScheme.primary,
        ),
        row(
          'expenses',
          l10n.txMonthExpenses,
          amount(totals.expenseMinor),
          theme.colorScheme.error,
        ),
        row(
          'net',
          l10n.txMonthNet,
          amount(net, signed: true),
          net < 0 ? theme.colorScheme.error : theme.colorScheme.primary,
        ),
      ],
    );
  }
}

/// Day section header: date label plus the day's net total.
class _DayHeader extends StatelessWidget {
  const new({required this.group});

  final DayGroup group;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final today = dateOnly(DateTime.now());
    final label = group.date == today
        ? l10n.txToday
        : group.date == dayBefore(today)
        ? l10n.txYesterday
        : DateFormat.yMMMd(localeTag).format(group.date);
    final codes = group.totals.keys.toList()..sort();
    final netText = codes.isEmpty
        ? ''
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

/// One transaction row; tapping opens the detail sheet.
class _TransactionTile extends StatelessWidget {
  const new({
    required this.transaction,
    required this.accountsById,
    required this.categoriesById,
  });

  final Transaction transaction;
  final Map<String, Account> accountsById;
  final Map<String, Category> categoriesById;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final category = transaction.categoryId == null
        ? null
        : categoriesById[transaction.categoryId];
    final account = accountsById[transaction.accountId];

    final String title;
    final String subtitle;
    if (transaction.type == TransactionType.transfer) {
      final toName = transaction.toAccountId == null
          ? ''
          : (accountsById[transaction.toAccountId]?.name ?? '');
      title = l10n.txTransferAccounts(account?.name ?? '', toName);
      final note = transaction.note?.trim() ?? '';
      subtitle = note.isNotEmpty
          ? note
          : transactionTypeLabel(transaction.type, l10n);
    } else {
      final payee = transaction.payee?.trim() ?? '';
      final categoryName = category?.name;
      title = payee.isNotEmpty
          ? payee
          : (categoryName ?? transactionTypeLabel(transaction.type, l10n));
      final note = transaction.note?.trim() ?? '';
      subtitle = [
        if (account != null) account.name,
        if (payee.isNotEmpty && categoryName != null) categoryName,
        if (note.isNotEmpty && payee.isEmpty) note,
      ].join(' · ');
    }

    final signedMinor = transaction.type == TransactionType.expense
        ? -transaction.amountMinor
        : transaction.amountMinor;
    final Color amountColor;
    switch (transaction.type) {
      case TransactionType.expense:
        amountColor = theme.colorScheme.error;
      case TransactionType.income:
        amountColor = theme.colorScheme.primary;
      case TransactionType.transfer:
        amountColor = theme.colorScheme.onSurfaceVariant;
    }

    return ListTile(
      key: Key('txTile-${transaction.id}'),
      leading: _LeadingIcon(transaction: transaction, category: category),
      title: Text(title),
      subtitle: subtitle.isEmpty ? null : Text(subtitle),
      trailing: Text(
        formatMoney(
          Money(
            minorUnits: signedMinor,
            currencyCode: transaction.currencyCode,
          ),
          locale: localeTag,
        ),
        style: theme.textTheme.titleMedium?.copyWith(color: amountColor),
      ),
      onTap: () => unawaited(
        showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => TransactionDetailSheet(transactionId: transaction.id),
        ),
      ),
    );
  }
}

class _LeadingIcon extends StatelessWidget {
  const new({required this.transaction, required this.category});

  final Transaction transaction;
  final Category? category;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final IconData icon;
    final Color background;
    final Color foreground;
    if (transaction.type == TransactionType.transfer) {
      icon = transactionTypeIcon(transaction.type);
      background = theme.colorScheme.secondaryContainer;
      foreground = theme.colorScheme.onSecondaryContainer;
    } else if (category != null) {
      icon = categoryIconData(category!);
      background =
          categoryAvatarColor(category!) ?? theme.colorScheme.primaryContainer;
      foreground = theme.colorScheme.onPrimaryContainer;
    } else {
      icon = Icons.label_outline;
      background = theme.colorScheme.surfaceContainerHighest;
      foreground = theme.colorScheme.onSurfaceVariant;
    }
    return CircleAvatar(
      backgroundColor: background,
      foregroundColor: foreground,
      child: Icon(icon),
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
