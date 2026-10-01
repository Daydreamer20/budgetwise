import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:drift/drift.dart';

/// The kind of ledger entry a transaction row represents.
///
/// A transfer is a single row linking two accounts; balance math treats it
/// as an outflow from [Transactions.accountId] and an inflow to
/// [Transactions.toAccountId].
enum TransactionType {
  /// Money spent.
  expense,

  /// Money received.
  income,

  /// Money moved between two accounts.
  transfer,
}

/// Ledger entries: expenses, income, and transfers.
///
/// Amounts are integer minor units in [currencyCode]; never `double`.
/// Exchange rates are decimal strings, parsed to rationals by callers.
///
/// Indexes (v4 schema): the reports aggregates filter on [occurredAt],
/// [accountId], [categoryId], [type] and [payee], so each gets a dedicated
/// index — see DECISIONS.md for the index choices and query-plan findings.
/// Index (v6 schema): unique ([recurringRuleId], [dueDate]) for recurring
/// engine idempotency.
@TableIndex(name: 'idx_transactions_occurred_at', columns: {#occurredAt})
@TableIndex(name: 'idx_transactions_account_id', columns: {#accountId})
@TableIndex(name: 'idx_transactions_category_id', columns: {#categoryId})
@TableIndex(name: 'idx_transactions_type', columns: {#type})
@TableIndex(name: 'idx_transactions_payee', columns: {#payee})
// Idempotency for the recurring engine (Phase 4, Task 2): one occurrence
// per (rule, due date). SQLite treats NULLs as distinct in unique indexes,
// so the NULL recurringRuleId on ordinary transactions never conflicts.
@TableIndex(
  name: 'idx_transactions_recurring_rule_due',
  columns: {#recurringRuleId, #dueDate},
  unique: true,
)
class Transactions extends Table {
  /// UUID v4 primary key.
  TextColumn get id => text()();

  /// Expense, income, or transfer — stored as the enum name.
  TextColumn get type => textEnum<TransactionType>()();

  /// Signed amount in minor units of [currencyCode] (always non-negative;
  /// the sign comes from [type]).
  IntColumn get amountMinor => integer()();

  /// ISO 4217 currency code of [amountMinor].
  TextColumn get currencyCode => text()();

  /// Account the money leaves (expense/transfer) or enters (income).
  @ReferenceName('accountTransactions')
  TextColumn get accountId => text().references(Accounts, #id)();

  /// Destination account for transfers; null otherwise.
  @ReferenceName('incomingTransfers')
  TextColumn get toAccountId => text().nullable().references(Accounts, #id)();

  /// Category; null for transfers and uncategorized entries.
  TextColumn get categoryId => text().nullable().references(Categories, #id)();

  /// Payee or payer free text.
  TextColumn get payee => text().nullable()();

  /// Free-form note.
  TextColumn get note => text().nullable()();

  /// When the transaction happened (user-facing date, not insert time).
  DateTimeColumn get occurredAt => dateTime()();

  /// Exchange rate for cross-currency transfers, as a decimal string;
  /// null when not applicable.
  TextColumn get exchangeRate => text().nullable()();

  /// Transfer fee in minor units; null/zero when not applicable.
  IntColumn get transferFeeMinor => integer().nullable()();

  /// Recurring rule this entry was posted from; null for one-offs.
  TextColumn get recurringRuleId => text().nullable()();

  /// The schedule date this entry was posted for (date-only, local
  /// midnight). Set on auto-posted recurring entries and on confirmed
  /// ask-first entries; null otherwise. Unlike [occurredAt] — which the
  /// user may edit — [dueDate] is immutable and is half of the unique
  /// (recurringRuleId, dueDate) pair the engine's idempotency rests on.
  DateTimeColumn get dueDate => dateTime().nullable()();

  /// UUID of the parent entry for splits; null for standalone entries.
  TextColumn get splitParentId => text().nullable()();

  /// UUID of the entry this entry refunds; null otherwise.
  TextColumn get refundOfId => text().nullable()();

  /// Soft-delete timestamp; null means the entry is live.
  DateTimeColumn get deletedAt => dateTime().nullable()();

  /// Row creation timestamp.
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  /// Row last-update timestamp (maintained by the DAOs).
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}
