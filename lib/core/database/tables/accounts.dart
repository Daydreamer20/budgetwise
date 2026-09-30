import 'package:drift/drift.dart';

/// The kind of financial account.
///
/// Loan accounts carry negative balances naturally; the balance sign is
/// derived from transactions, not from the type.
enum AccountType {
  /// Physical cash.
  cash,

  /// Bank checking or savings account.
  bank,

  /// Credit card (typically a negative balance).
  creditCard,

  /// Mobile/digital wallet.
  ewallet,

  /// Loan or debt account (typically a negative balance).
  loan,

  /// Investment or brokerage account.
  investment,
}

/// Financial accounts holding money: cash, bank, cards, wallets, loans.
///
/// Balances are derived (`openingBalanceMinor` + signed transaction sums);
/// money is stored as integer minor units, never `double`.
class Accounts extends Table {
  /// UUID v4 primary key.
  TextColumn get id => text()();

  /// Display name, e.g. "Cash", "BDO Checking".
  TextColumn get name => text()();

  /// Kind of account, stored as the enum name.
  TextColumn get type => textEnum<AccountType>()();

  /// ISO 4217 currency code, e.g. "PHP", "USD".
  TextColumn get currencyCode => text()();

  /// Balance at [openingDate], in minor units (can be negative).
  IntColumn get openingBalanceMinor => integer()();

  /// Date the opening balance was recorded.
  DateTimeColumn get openingDate => dateTime()();

  /// Credit limit in minor units (credit cards); null when not applicable.
  IntColumn get creditLimitMinor => integer().nullable()();

  /// Statement billing day of month (credit cards); null when not applicable.
  IntColumn get billingDay => integer().nullable()();

  /// Payment due day of month (credit cards); null when not applicable.
  IntColumn get dueDay => integer().nullable()();

  /// Hex color for the account avatar, e.g. "#0B6E4F"; null for default.
  TextColumn get color => text().nullable()();

  /// Icon key; null for default.
  TextColumn get icon => text().nullable()();

  /// Archived accounts are hidden from pickers but keep their history.
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();

  /// Manual ordering in the accounts list (ascending).
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  /// Row creation timestamp.
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  /// Row last-update timestamp (maintained by the DAOs).
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}
