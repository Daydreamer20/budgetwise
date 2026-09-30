import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/money/money_format.dart';
import 'package:budgetwise/features/accounts/data/accounts_providers.dart';
import 'package:budgetwise/features/accounts/presentation/account_format.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Reactive balance text for one account.
///
/// Shows a small progress indicator while the balance stream has not
/// emitted yet, and an error icon if derivation fails.
class AccountBalanceText extends ConsumerWidget {
  /// Creates the balance text for [accountId].
  const new({required this.accountId, this.style, super.key});

  /// The account whose balance is shown.
  final String accountId;

  /// Optional text style override.
  final TextStyle? style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balanceAsync = ref.watch(accountBalanceProvider(accountId));
    final locale = Localizations.localeOf(context).toLanguageTag();
    return balanceAsync.when(
      data: (balance) => Text(
        formatMoney(balance, locale: locale),
        style:
            style ??
            Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w600),
      ),
      loading: () => const SizedBox(
        width: 16,
        height: 16,
        child: CircularProgressIndicator(strokeWidth: 2),
      ),
      error: (_, _) => const Icon(Icons.error_outline, size: 20),
    );
  }
}

/// One row in the accounts list.
///
/// The leading avatar, name, and type label come from the account row; the
/// trailing slot is composed by the parent (balance + archive/drag actions).
class AccountTile extends StatelessWidget {
  /// Creates the tile.
  const new({
    required this.account,
    required this.trailing,
    this.onTap,
    super.key,
  });

  /// The account row to display.
  final Account account;

  /// Trailing widgets (balance text, action buttons, drag handle).
  final Widget trailing;

  /// Called when the tile is tapped (opens the editor).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final avatarColor =
        accountAvatarColor(account) ??
        Theme.of(context).colorScheme.primaryContainer;
    final iconColor = accountAvatarColor(account) == null
        ? Theme.of(context).colorScheme.onPrimaryContainer
        : Colors.white;
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: avatarColor,
        child: Icon(accountIconData(account), color: iconColor),
      ),
      title: Text(account.name),
      subtitle: Text(accountTypeLabel(account.type, l10n)),
      trailing: trailing,
      onTap: onTap,
    );
  }
}
