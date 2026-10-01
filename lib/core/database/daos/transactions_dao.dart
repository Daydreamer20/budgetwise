import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

part 'transactions_dao.g.dart';

/// Data access for [Transactions]: reactive streams plus CRUD.
///
/// Deletion is soft ([Transactions.deletedAt]); streams exclude soft-deleted
/// rows unless [watchTransactions] is called with `includeDeleted: true`.
@DriftAccessor(tables: [Transactions])
class TransactionsDao extends DatabaseAccessor<AppDatabase>
    with _$TransactionsDaoMixin {
  /// Creates the DAO on the given database.
  new(super.attachedDatabase);

  /// Watches transactions ordered by [Transactions.occurredAt] descending.
  ///
  /// Optional filters: [accountId], [categoryId], [type], and the
  /// [from] (inclusive) / [to] (exclusive) [Transactions.occurredAt] window.
  /// [limit] caps the number of rows (newest first).
  /// Soft-deleted rows are excluded unless [includeDeleted] is true.
  Stream<List<Transaction>> watchTransactions({
    String? accountId,
    String? categoryId,
    TransactionType? type,
    DateTime? from,
    DateTime? to,
    bool includeDeleted = false,
    int? limit,
  }) {
    final query = select(transactions)
      ..orderBy([(t) => OrderingTerm.desc(t.occurredAt)])
      ..where((t) {
        Expression<bool> filter = const Constant(true);
        if (accountId != null) {
          filter = filter & t.accountId.equals(accountId);
        }
        if (categoryId != null) {
          filter = filter & t.categoryId.equals(categoryId);
        }
        if (type != null) {
          filter = filter & t.type.equalsValue(type);
        }
        if (from != null) {
          filter = filter & t.occurredAt.isBiggerOrEqualValue(from);
        }
        if (to != null) {
          filter = filter & t.occurredAt.isSmallerThanValue(to);
        }
        if (!includeDeleted) {
          filter = filter & t.deletedAt.isNull();
        }
        return filter;
      });
    if (limit != null) {
      query.limit(limit);
    }
    return query.watch();
  }

  /// Watches transactions touching [accountId] as source or destination leg,
  /// ordered by [Transactions.occurredAt] descending.
  ///
  /// Balance derivation needs both transfer legs, so this filters on
  /// [Transactions.accountId] **or** [Transactions.toAccountId].
  /// Soft-deleted rows are excluded unless [includeDeleted] is true.
  Stream<List<Transaction>> watchTransactionsForAccount(
    String accountId, {
    bool includeDeleted = false,
  }) {
    final query = select(transactions)
      ..orderBy([(t) => OrderingTerm.desc(t.occurredAt)])
      ..where((t) {
        var legs =
            t.accountId.equals(accountId) | t.toAccountId.equals(accountId);
        if (!includeDeleted) {
          legs = legs & t.deletedAt.isNull();
        }
        return legs;
      });
    return query.watch();
  }

  /// Watches a single transaction by [id]; emits null when it is gone.
  Stream<Transaction?> watchTransactionById(String id) {
    return (select(
      transactions,
    )..where((t) => t.id.equals(id))).watchSingleOrNull();
  }

  /// One-shot fetch of transactions, ordered by [Transactions.occurredAt]
  /// ascending (then id) so exports read chronologically.
  ///
  /// Optional filters mirror [watchTransactions]: a [types] set (empty
  /// matches no rows; null means all types), the [from] (inclusive) / [to]
  /// (exclusive) [Transactions.occurredAt] window, and [currencyCode].
  /// Soft-deleted rows are excluded.
  Future<List<Transaction>> getTransactions({
    Set<TransactionType>? types,
    DateTime? from,
    DateTime? to,
    String? currencyCode,
  }) {
    final query = select(transactions)
      ..orderBy([
        (t) => OrderingTerm.asc(t.occurredAt),
        (t) => OrderingTerm.asc(t.id),
      ])
      ..where((t) {
        Expression<bool> filter = const Constant(true);
        if (types != null) {
          Expression<bool> typeFilter = const Constant(false);
          for (final type in types) {
            typeFilter = typeFilter | t.type.equalsValue(type);
          }
          filter = filter & typeFilter;
        }
        if (from != null) {
          filter = filter & t.occurredAt.isBiggerOrEqualValue(from);
        }
        if (to != null) {
          filter = filter & t.occurredAt.isSmallerThanValue(to);
        }
        if (currencyCode != null) {
          filter = filter & t.currencyCode.equals(currencyCode);
        }
        return filter & t.deletedAt.isNull();
      });
    return query.get();
  }

  /// Inserts a transaction and returns its generated UUID.
  ///
  /// [amountMinor] is in minor units of [currencyCode] and must be
  /// non-negative; the sign comes from [type]. [dueDate] marks the
  /// schedule date for recurring occurrences (see [insertRecurringOccurrence]).
  Future<String> createTransaction({
    required TransactionType type,
    required int amountMinor,
    required String currencyCode,
    required String accountId,
    required DateTime occurredAt,
    String? toAccountId,
    String? categoryId,
    String? payee,
    String? note,
    String? exchangeRate,
    int? transferFeeMinor,
    String? recurringRuleId,
    DateTime? dueDate,
    String? splitParentId,
    String? refundOfId,
  }) async {
    final id = const Uuid().v4();
    await into(transactions).insert(
      TransactionsCompanion.insert(
        id: id,
        type: type,
        amountMinor: amountMinor,
        currencyCode: currencyCode,
        accountId: accountId,
        occurredAt: occurredAt,
        toAccountId: Value(toAccountId),
        categoryId: Value(categoryId),
        payee: Value(payee),
        note: Value(note),
        exchangeRate: Value(exchangeRate),
        transferFeeMinor: Value(transferFeeMinor),
        recurringRuleId: Value(recurringRuleId),
        dueDate: Value(dueDate),
        splitParentId: Value(splitParentId),
        refundOfId: Value(refundOfId),
      ),
    );
    return id;
  }

  /// The occurrence dates already posted for [ruleId], oldest first.
  ///
  /// Soft-deleted rows are included: a deleted posting still marks its
  /// occurrence as processed, so the recurring engine never re-posts an
  /// occurrence the user deliberately removed.
  Future<List<DateTime>> getPostedDueDates(String ruleId) async {
    final rows =
        await (select(transactions)
              ..where(
                (t) => t.recurringRuleId.equals(ruleId) & t.dueDate.isNotNull(),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.dueDate)]))
            .get();
    return [for (final row in rows) row.dueDate!];
  }

  /// Inserts one recurring occurrence, idempotently.
  ///
  /// The insert runs as `INSERT OR IGNORE` against the unique
  /// ([Transactions.recurringRuleId], [Transactions.dueDate]) index, so two
  /// concurrent engine runs racing on the same occurrence produce exactly
  /// one row. Returns true when this call inserted the row, false when an
  /// occurrence for ([recurringRuleId], [dueDate]) already existed.
  ///
  /// [dueDate] is the schedule date (date-only); [occurredAt] is the
  /// user-facing date and defaults to [dueDate]. [recurringRuleId] is
  /// required — one-off transactions go through [createTransaction].
  Future<bool> insertRecurringOccurrence({
    required TransactionType type,
    required int amountMinor,
    required String currencyCode,
    required String accountId,
    required DateTime dueDate,
    required String recurringRuleId,
    DateTime? occurredAt,
    String? toAccountId,
    String? categoryId,
    String? payee,
    String? note,
  }) async {
    final id = const Uuid().v4();
    final day = dateOnly(dueDate);
    await into(transactions).insert(
      TransactionsCompanion.insert(
        id: id,
        type: type,
        amountMinor: amountMinor,
        currencyCode: currencyCode,
        accountId: accountId,
        occurredAt: occurredAt ?? day,
        toAccountId: Value(toAccountId),
        categoryId: Value(categoryId),
        payee: Value(payee),
        note: Value(note),
        recurringRuleId: Value(recurringRuleId),
        dueDate: Value(day),
      ),
      mode: InsertMode.insertOrIgnore,
    );
    // The unique index guarantees at most one row for (ruleId, dueDate);
    // this call won the race exactly when that row carries our id.
    final winner =
        await (select(transactions)..where(
              (t) =>
                  t.recurringRuleId.equals(recurringRuleId) &
                  t.dueDate.equals(day),
            ))
            .getSingleOrNull();
    return winner?.id == id;
  }

  /// Updates the transaction with [id]; [companion] holds changed fields.
  ///
  /// [Transactions.updatedAt] is always refreshed to now.
  Future<void> updateTransaction(
    String id,
    TransactionsCompanion companion,
  ) async {
    await (update(transactions)..where((t) => t.id.equals(id))).write(
      companion.copyWith(updatedAt: Value(DateTime.now())),
    );
  }

  /// Soft-deletes the transaction with [id] (sets [Transactions.deletedAt]).
  Future<void> softDeleteTransaction(String id) async {
    await (update(transactions)..where((t) => t.id.equals(id))).write(
      TransactionsCompanion(
        deletedAt: Value(DateTime.now()),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Restores a soft-deleted transaction (clears [Transactions.deletedAt]).
  Future<void> restoreTransaction(String id) async {
    await (update(transactions)..where((t) => t.id.equals(id))).write(
      TransactionsCompanion(
        deletedAt: const Value(null),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Hard-deletes the transaction with [id].
  Future<void> deleteTransaction(String id) async {
    await (delete(transactions)..where((t) => t.id.equals(id))).go();
  }
}
