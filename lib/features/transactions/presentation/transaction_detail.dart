import 'dart:async';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/haptics/haptics_providers.dart';
import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/core/widgets/money_text.dart';
import 'package:budgetwise/features/accounts/data/accounts_providers.dart';
import 'package:budgetwise/features/transactions/data/transactions_providers.dart';
import 'package:budgetwise/features/transactions/presentation/category_format.dart';
import 'package:budgetwise/features/transactions/presentation/quick_add_sheet.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

/// Detail view for a single transaction.
///
/// Shows the amount, accounts, category, date, payee and note, with
/// actions to edit, duplicate or delete. Deleting soft-deletes the row
/// and offers an undo snackbar; [onDeleted] runs after a successful
/// delete (or when the gone-state close button is tapped) — the sheet
/// host pops, the two-pane host clears its selection.
///
/// A [ConsumerStatefulWidget] so the async delete flow can guard with
/// [State.mounted] after each await.
class TransactionDetail extends ConsumerStatefulWidget {
  /// Creates the detail view for the transaction with [transactionId].
  const new({required this.transactionId, required this.onDeleted, super.key});

  /// Id of the transaction to show.
  final String transactionId;

  /// Called after the transaction is deleted, and from the gone-state
  /// close button when the transaction no longer exists.
  final VoidCallback onDeleted;

  @override
  ConsumerState<TransactionDetail> createState() => _TransactionDetailState();
}

class _TransactionDetailState extends ConsumerState<TransactionDetail> {
  Future<void> _edit(Transaction transaction) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => QuickAddSheet(transaction: transaction),
    );
  }

  Future<void> _duplicate(Transaction transaction) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => QuickAddSheet(duplicateOf: transaction),
    );
  }

  Future<void> _delete(Transaction transaction) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.txDeleteTitle),
        content: Text(l10n.txDeleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.txCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.txDelete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (!mounted) return;
    unawaited(ref.read(appHapticsProvider).destructive());
    final messenger = ScaffoldMessenger.of(context);
    // Read the DAO before the host dismisses this view: the undo closure
    // below runs after this widget is unmounted, when using ref would
    // throw.
    final dao = ref.read(transactionsDaoProvider);
    await dao.softDeleteTransaction(transaction.id);
    if (!mounted) return;
    widget.onDeleted();
    messenger.showSnackBar(
      SnackBar(
        content: Text(l10n.txDeleted),
        action: SnackBarAction(
          label: l10n.txUndo,
          onPressed: () => dao.restoreTransaction(transaction.id),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final transactionAsync = ref.watch(
      transactionStreamProvider(widget.transactionId),
    );
    return transactionAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(AppSpacing.xl),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => _Gone(l10n: l10n, onClose: widget.onDeleted),
      data: (transaction) {
        if (transaction == null) {
          return _Gone(l10n: l10n, onClose: widget.onDeleted);
        }
        return _DetailBody(
          transaction: transaction,
          onEdit: () => _edit(transaction),
          onDuplicate: () => _duplicate(transaction),
          onDelete: () => _delete(transaction),
        );
      },
    );
  }
}

/// Shown when the transaction no longer exists.
class _Gone extends StatelessWidget {
  /// Creates the placeholder.
  const new({required this.l10n, required this.onClose});

  /// Localizations.
  final AppLocalizations l10n;

  /// Runs when the close button is tapped.
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.txDeleted, style: Theme.of(context).textTheme.bodyLarge),
          const SizedBox(height: AppSpacing.md),
          TextButton(onPressed: onClose, child: Text(l10n.txClose)),
        ],
      ),
    );
  }
}

/// The detail content for a live transaction.
class _DetailBody extends ConsumerWidget {
  /// Creates the body.
  const new({
    required this.transaction,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
  });

  /// The transaction to display.
  final Transaction transaction;

  /// Edit action.
  final VoidCallback onEdit;

  /// Duplicate action.
  final VoidCallback onDuplicate;

  /// Delete action.
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final signedMinor = transaction.type == TransactionType.expense
        ? -transaction.amountMinor
        : transaction.amountMinor;
    final accountsAsync = ref.watch(accountsStreamProvider);

    String accountLabel(List<Account> accounts) {
      Account? byId(String id) {
        for (final account in accounts) {
          if (account.id == id) return account;
        }
        return null;
      }

      final from = byId(transaction.accountId)?.name ?? '';
      if (transaction.type != TransactionType.transfer) return from;
      final toId = transaction.toAccountId;
      final to = toId == null ? '' : (byId(toId)?.name ?? '');
      return '$from → $to';
    }

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: CircleAvatar(
              radius: 28,
              backgroundColor: theme.colorScheme.primaryContainer,
              child: Icon(
                transactionTypeIcon(transaction.type),
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          MoneyText(
            minorUnits: signedMinor,
            currencyCode: transaction.currencyCode,
            key: const Key('transactionDetailAmount'),
            style: theme.textTheme.headlineMedium,
            textAlign: TextAlign.center,
          ),
          Text(
            transactionTypeLabel(transaction.type, l10n),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.md),
          accountsAsync.when(
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
            data: (accounts) => _Row(
              icon: Icons.account_balance_wallet_outlined,
              label: l10n.txAccount,
              value: accountLabel(accounts),
            ),
          ),
          if (transaction.categoryId != null)
            _CategoryDetailRow(categoryId: transaction.categoryId!),
          _Row(
            icon: Icons.calendar_today_outlined,
            label: l10n.txDate,
            value: DateFormat.yMd(localeTag).format(transaction.occurredAt),
          ),
          if (transaction.payee != null && transaction.payee!.isNotEmpty)
            _Row(
              icon: Icons.person_outline,
              label: l10n.txPayee,
              value: transaction.payee!,
            ),
          if (transaction.note != null && transaction.note!.isNotEmpty)
            _Row(
              icon: Icons.notes_outlined,
              label: l10n.txNote,
              value: transaction.note!,
            ),
          const SizedBox(height: AppSpacing.md),
          // OverflowBar instead of a fixed Row: on narrow phones the
          // three actions don't fit side by side (72px overflow at
          // 390dp), so they wrap to a second line rather than clipping.
          OverflowBar(
            spacing: AppSpacing.sm,
            overflowSpacing: AppSpacing.xs,
            alignment: MainAxisAlignment.spaceEvenly,
            overflowAlignment: OverflowBarAlignment.center,
            children: [
              TextButton.icon(
                key: const Key('transactionDetailEdit'),
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined),
                label: Text(l10n.txEdit),
              ),
              TextButton.icon(
                key: const Key('transactionDetailDuplicate'),
                onPressed: onDuplicate,
                icon: const Icon(Icons.copy_outlined),
                label: Text(l10n.txDuplicate),
              ),
              TextButton.icon(
                key: const Key('transactionDetailDelete'),
                onPressed: onDelete,
                icon: Icon(
                  Icons.delete_outline,
                  color: theme.colorScheme.error,
                ),
                label: Text(
                  l10n.txDelete,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ),
    );
  }
}

/// A single icon + label + value row.
class _Row extends StatelessWidget {
  /// Creates the row.
  const new({required this.icon, required this.label, required this.value});

  /// Leading icon.
  final IconData icon;

  /// Row label.
  final String label;

  /// Row value.
  final String value;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          Icon(icon, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                Text(value, style: theme.textTheme.bodyLarge),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Category row that resolves the category name from its stream.
class _CategoryDetailRow extends ConsumerWidget {
  /// Creates the row.
  const new({required this.categoryId});

  /// Category id to resolve.
  final String categoryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final categoryAsync = ref.watch(categoryStreamProvider(categoryId));
    return categoryAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (category) {
        if (category == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Row(
            children: [
              Icon(
                categoryIconData(category),
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.txCategory,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(category.name, style: theme.textTheme.bodyLarge),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
