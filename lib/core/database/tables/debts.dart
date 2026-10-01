import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:drift/drift.dart';

/// Which way the money flowed when the debt was created.
enum DebtDirection {
  /// The user lent money to the counterparty (an asset to collect).
  lent,

  /// The user borrowed money from the counterparty (a liability to repay).
  borrowed,
}

/// Whether a debt is still outstanding.
enum DebtStatus {
  /// Balance remains (partially paid or untouched).
  open,

  /// Fully settled; kept for history.
  closed,
}

/// Person debts (PLAN.md Module G, G5): lent/borrowed ledger.
///
/// A debt records the original principal in [Debts.currencyCode] (integer
/// minor units, never `double`); partial payments live in [DebtPayments]
/// and the remaining balance is derived (principal − payments). Status is
/// an explicit [DebtStatus] the user (or the debts service) flips — it is
/// not derived from the balance, so a forgiven or written-off debt can be
/// closed with a nonzero remainder (see DECISIONS.md).
///
/// Index (v8 schema): [DebtPayments.debtId] for the per-debt payment
/// history and the paid-total aggregate.
@TableIndex(name: 'idx_debt_payments_debt_id', columns: {#debtId})
class DebtPayments extends Table {
  /// UUID v4 primary key.
  TextColumn get id => text()();

  /// The debt this payment settles; deleting the debt deletes its
  /// payments (the DAO enforces the cascade in one transaction — SQLite
  /// foreign-key enforcement is off in this app, matching the
  /// `BudgetsDao.deleteBudget` precedent).
  TextColumn get debtId =>
      text().references(Debts, #id, onDelete: KeyAction.cascade)();

  /// Payment amount in minor units of the debt's currency; positive.
  /// For a lent debt this is money received back, for a borrowed debt
  /// money repaid — either way it reduces the remaining balance.
  IntColumn get amountMinor => integer()();

  /// The date the payment happened (date-only, local midnight).
  DateTimeColumn get date => dateTime()();

  /// Free-form note.
  TextColumn get note => text().nullable()();

  /// The real transaction this payment is linked to; null for manual
  /// entries. Detaches (SET NULL) when the transaction is hard-deleted;
  /// soft-deleted transactions detach via
  /// `DebtsDao.detachTransaction` (see DECISIONS.md).
  TextColumn get linkedTransactionId => text().nullable().references(
    Transactions,
    #id,
    onDelete: KeyAction.setNull,
  )();

  /// Row creation timestamp.
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Person debts: who, which direction, how much, when it is due.
class Debts extends Table {
  /// UUID v4 primary key.
  TextColumn get id => text()();

  /// Lent (user is the creditor) or borrowed (user is the debtor).
  TextColumn get direction => textEnum<DebtDirection>()();

  /// Who the debt is with (free text, e.g. "Marco").
  TextColumn get counterparty => text()();

  /// Original principal in minor units of [currencyCode]; positive.
  IntColumn get amountMinor => integer()();

  /// ISO 4217 currency code of [amountMinor]. Payments are denominated
  /// in the debt's currency (see DECISIONS.md).
  TextColumn get currencyCode => text()();

  /// The date the debt was incurred (date-only, local midnight).
  DateTimeColumn get date => dateTime()();

  /// Optional due date (date-only, local midnight); null = no due date.
  DateTimeColumn get dueDate => dateTime().nullable()();

  /// Open or closed — flipped explicitly, never derived (see the table
  /// doc comment).
  TextColumn get status => textEnum<DebtStatus>()();

  /// Free-form note.
  TextColumn get note => text().nullable()();

  /// Row creation timestamp.
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  /// Row last-update timestamp (maintained by the DAOs).
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}
