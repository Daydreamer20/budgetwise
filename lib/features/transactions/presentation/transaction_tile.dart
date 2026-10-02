import 'dart:async';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/widgets/money_text.dart';
import 'package:budgetwise/features/transactions/presentation/category_format.dart';
import 'package:budgetwise/features/transactions/presentation/transaction_detail_sheet.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// One transaction row, shared by the transactions list and the dashboard.
///
/// Tapping opens the [TransactionDetailSheet] by default; callers may pass
/// [onTap] instead (the two-pane transactions layout selects the row rather
/// than opening a sheet). Amounts are signed and color-coded by type;
/// transfers render in a neutral tone.
class TransactionTile extends StatelessWidget {
  /// Creates a transaction row.
  const new({
    required this.transaction,
    required this.accountsById,
    required this.categoriesById,
    this.onTap,
    this.selected = false,
    super.key,
  });

  /// The transaction to render.
  final Transaction transaction;

  /// Accounts keyed by id, for row titles.
  final Map<String, Account> accountsById;

  /// Categories keyed by id, for row titles and icons.
  final Map<String, Category> categoriesById;

  /// Tap handler. When null, the tile opens the [TransactionDetailSheet].
  final VoidCallback? onTap;

  /// Whether the row is the currently selected one (two-pane layouts).
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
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
      trailing: MoneyText(
        minorUnits: signedMinor,
        currencyCode: transaction.currencyCode,
        style: theme.textTheme.titleMedium?.copyWith(color: amountColor),
      ),
      selected: selected,
      selectedTileColor: theme.colorScheme.secondaryContainer,
      onTap:
          onTap ??
          () => unawaited(
            showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) =>
                  TransactionDetailSheet(transactionId: transaction.id),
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
