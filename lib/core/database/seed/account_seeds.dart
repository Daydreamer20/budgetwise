import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:meta/meta.dart';

/// A single account in a seed definition, before it is persisted.
@immutable
class AccountSeed {
  /// Creates a seed definition.
  const new({
    required this.name,
    required this.type,
    required this.currencyCode,
    this.openingBalanceMinor = 0,
    this.sortOrder = 0,
  });

  /// Canonical English display name, e.g. "Cash".
  ///
  /// Seed names are data constants, not UI strings: they are never passed
  /// to `Text` widgets directly.
  final String name;

  /// Kind of account.
  final AccountType type;

  /// ISO 4217 currency code, e.g. "PHP".
  final String currencyCode;

  /// Opening balance in minor units.
  final int openingBalanceMinor;

  /// Manual ordering in the accounts list (ascending).
  final int sortOrder;
}

/// The default "Cash" account offered by the setup wizard
/// (Phase 1, Task 8).
///
/// [currencyCode] is resolved from settings at wizard time; this only
/// describes the row to insert.
AccountSeed defaultCashAccount({required String currencyCode}) {
  return AccountSeed(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: currencyCode,
  );
}
