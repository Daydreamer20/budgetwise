import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Localized label for an [AccountType].
String accountTypeLabel(AccountType type, AppLocalizations l10n) {
  switch (type) {
    case AccountType.cash:
      return l10n.accountsTypeCash;
    case AccountType.bank:
      return l10n.accountsTypeBank;
    case AccountType.creditCard:
      return l10n.accountsTypeCreditCard;
    case AccountType.ewallet:
      return l10n.accountsTypeEwallet;
    case AccountType.loan:
      return l10n.accountsTypeLoan;
    case AccountType.investment:
      return l10n.accountsTypeInvestment;
  }
}

/// Preset icons offered in the account editor.
///
/// Stored by list index in [Account.icon]: [IconData]'s constructor
/// parameters are `@mustBeConst`, so an icon cannot be rebuilt from a
/// runtime codepoint and must be looked up from this static table.
const List<IconData> accountPresetIcons = <IconData>[
  Icons.wallet,
  Icons.account_balance,
  Icons.credit_card,
  Icons.smartphone,
  Icons.trending_up,
  Icons.savings,
  Icons.payments,
  Icons.home,
];

/// Icon for an account, from its stored preset-index string.
///
/// Falls back to a wallet icon when [Account.icon] is missing or malformed.
IconData accountIconData(Account account) {
  final index = int.tryParse(account.icon ?? '');
  if (index == null || index < 0 || index >= accountPresetIcons.length) {
    return Icons.account_balance_wallet;
  }
  return accountPresetIcons[index];
}

/// Background color for an account avatar, from its stored `#RRGGBB` string.
///
/// Returns null when [Account.color] is missing or malformed so callers can
/// fall back to a theme color.
Color? accountAvatarColor(Account account) {
  final hex = account.color;
  if (hex == null) return null;
  final rgb = int.tryParse(hex.replaceFirst('#', ''), radix: 16);
  if (rgb == null) return null;
  return Color(0xFF000000 | rgb);
}
