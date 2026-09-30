import 'dart:async';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/money/money_format.dart';

import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/features/accounts/data/accounts_providers.dart';
import 'package:budgetwise/features/accounts/presentation/account_editor_sheet.dart';
import 'package:budgetwise/features/accounts/presentation/account_tile.dart';
import 'package:budgetwise/features/accounts/presentation/archived_accounts_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Accounts list: net-worth header, reorderable account rows with live
/// balances, archive actions, and the add/edit sheet.
///
/// Reached at `/accounts`; archived accounts live at `/accounts/archived`.
class AccountsScreen extends ConsumerWidget {
  /// Creates the accounts screen.
  const new({super.key});

  void _openEditor(BuildContext context, {Account? account}) {
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => AccountEditorSheet(account: account),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final accountsAsync = ref.watch(accountsStreamProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.accountsTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.archive_outlined),
            tooltip: l10n.accountsArchived,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const ArchivedAccountsScreen(),
              ),
            ),
          ),
        ],
      ),
      body: accountsAsync.when(
        data: (accounts) => Column(
          children: [
            const NetWorthHeader(),
            Expanded(
              child: accounts.isEmpty
                  ? const _EmptyAccounts()
                  : _AccountsList(accounts: accounts),
            ),
          ],
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(l10n.accountsLoadError)),
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: l10n.accountsAdd,
        onPressed: () => _openEditor(context),
        child: const Icon(Icons.add),
      ),
    );
  }
}

/// Net-worth header: one total row per currency across active accounts.
class NetWorthHeader extends ConsumerWidget {
  /// Creates the header.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final netWorthAsync = ref.watch(netWorthProvider);
    return Card(
      margin: const EdgeInsets.all(AppSpacing.md),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.accountsNetWorth,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: AppSpacing.xs),
            netWorthAsync.when(
              data: (totals) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final total in totals.values)
                    Text(
                      formatMoney(total, locale: locale),
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                ],
              ),
              loading: () => const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              error: (_, _) => Text(l10n.accountsLoadError),
            ),
          ],
        ),
      ),
    );
  }
}

/// Empty state shown before the first account is created.
class _EmptyAccounts extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.account_balance_wallet_outlined,
              size: AppSpacing.xxl,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              l10n.accountsEmpty,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.accountsEmptyHint,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reorderable list of active accounts.
class _AccountsList extends ConsumerWidget {
  const new({required this.accounts});

  /// Accounts in display order.
  final List<Account> accounts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return ReorderableListView.builder(
      itemCount: accounts.length,
      itemBuilder: (context, index) {
        final account = accounts[index];
        return AccountTile(
          key: ValueKey(account.id),
          account: account,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AccountBalanceText(accountId: account.id),
              IconButton(
                icon: const Icon(Icons.archive_outlined),
                tooltip: l10n.accountsArchive,
                onPressed: () => ref
                    .read(accountsDaoProvider)
                    .setAccountArchived(account.id, archived: true),
              ),
              ReorderableDragStartListener(
                index: index,
                child: const Icon(Icons.drag_handle),
              ),
            ],
          ),
          onTap: () => showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            builder: (_) => AccountEditorSheet(account: account),
          ),
        );
      },
      onReorderItem: (oldIndex, newIndex) async {
        final ids = accounts.map((a) => a.id).toList();
        final moved = ids.removeAt(oldIndex);
        // onReorderItem's newIndex is already adjusted for the removed item.
        ids.insert(newIndex, moved);
        await ref.read(accountsDaoProvider).reorderAccounts(ids);
      },
    );
  }
}
