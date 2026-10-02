import 'package:budgetwise/core/widgets/empty_state.dart';
import 'package:budgetwise/features/accounts/data/accounts_providers.dart';
import 'package:budgetwise/features/accounts/presentation/account_tile.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Archived accounts, with unarchive actions.
///
/// Archived accounts keep their history but are hidden from pickers and
/// the main list.
class ArchivedAccountsScreen extends ConsumerWidget {
  /// Creates the archived-accounts screen.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final archivedAsync = ref.watch(archivedAccountsStreamProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.accountsArchived)),
      body: archivedAsync.when(
        data: (accounts) => accounts.isEmpty
            ? EmptyState(
                icon: Icons.archive_outlined,
                title: l10n.accountsArchivedEmpty,
                body: l10n.accountsArchivedEmptyBody,
              )
            : ListView.builder(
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
                          icon: const Icon(Icons.unarchive_outlined),
                          tooltip: l10n.accountsUnarchive,
                          onPressed: () => ref
                              .read(accountsDaoProvider)
                              .setAccountArchived(account.id, archived: false),
                        ),
                      ],
                    ),
                  );
                },
              ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(l10n.accountsLoadError)),
      ),
    );
  }
}
