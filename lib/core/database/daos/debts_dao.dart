import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/debts.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:drift/drift.dart';
import 'package:meta/meta.dart';
import 'package:uuid/uuid.dart';

part 'debts_dao.g.dart';

/// A debt with its derived paid total.
///
/// [remainingMinor] is `debt.amountMinor - paidMinor` in minor units of
/// the debt's currency; it can go negative on overpayment (callers decide
/// how to present that).
@immutable
class DebtWithRemaining {
  /// Creates a debt-with-remaining view.
  const new({required this.debt, required this.paidMinor});

  /// The debt row.
  final Debt debt;

  /// Sum of payments in minor units of the debt's currency.
  final int paidMinor;

  /// `debt.amountMinor - paidMinor`; negative on overpayment.
  int get remainingMinor => debt.amountMinor - paidMinor;
}

/// Data access for [Debts] and [DebtPayments]: reactive streams plus CRUD.
///
/// Rows are written through the debts service (Phase 5, Task 3), which
/// validates the draft (positive principal, supported currency, sensible
/// dates) before calling here; the DAO itself does no domain validation.
/// Debt status is flipped explicitly via [setDebtStatus]/[closeDebt]/
/// [reopenDebt] — it is never derived from the balance (see DECISIONS.md).
@DriftAccessor(tables: [Debts, DebtPayments])
class DebtsDao extends DatabaseAccessor<AppDatabase> with _$DebtsDaoMixin {
  /// Creates the DAO on the given database.
  new(super.attachedDatabase);

  /// Watches debts, newest first.
  ///
  /// Pass [status] to filter open/closed, [direction] to filter
  /// lent/borrowed; both null watches everything.
  Stream<List<Debt>> watchDebts({
    DebtStatus? status,
    DebtDirection? direction,
  }) {
    final query = select(debts)
      ..orderBy([
        (d) => OrderingTerm.desc(d.date),
        (d) => OrderingTerm.desc(d.createdAt),
      ])
      ..where((d) {
        Expression<bool> predicate = const Constant(true);
        if (status != null) {
          predicate = predicate & d.status.equalsValue(status);
        }
        if (direction != null) {
          predicate = predicate & d.direction.equalsValue(direction);
        }
        return predicate;
      });
    return query.watch();
  }

  /// One-shot fetch of debts ordered and filtered like [watchDebts].
  Future<List<Debt>> getDebts({DebtStatus? status, DebtDirection? direction}) {
    final query = select(debts)
      ..orderBy([
        (d) => OrderingTerm.desc(d.date),
        (d) => OrderingTerm.desc(d.createdAt),
      ])
      ..where((d) {
        Expression<bool> predicate = const Constant(true);
        if (status != null) {
          predicate = predicate & d.status.equalsValue(status);
        }
        if (direction != null) {
          predicate = predicate & d.direction.equalsValue(direction);
        }
        return predicate;
      });
    return query.get();
  }

  /// Watches the debt with [id]; emits null when it does not exist.
  Stream<Debt?> watchDebtById(String id) {
    return (select(debts)..where((d) => d.id.equals(id))).watchSingleOrNull();
  }

  /// One-shot fetch of the debt with [id]; null when it does not exist.
  Future<Debt?> getDebt(String id) {
    return (select(debts)..where((d) => d.id.equals(id))).getSingleOrNull();
  }

  /// Watches every debt with its derived paid total, newest debt first.
  ///
  /// The paid total is the sum of the debt's payments, computed in SQL
  /// (`SUM` over a left join); debts with no payments read 0. Filters
  /// like [watchDebts].
  Stream<List<DebtWithRemaining>> watchDebtsWithRemaining({
    DebtStatus? status,
    DebtDirection? direction,
  }) {
    final paidSum = debtPayments.amountMinor.sum();
    final query = selectOnly(debts)
      ..addColumns([...debts.$columns, paidSum])
      ..join([
        leftOuterJoin(
          debtPayments,
          debtPayments.debtId.equalsExp(debts.id),
          useColumns: false,
        ),
      ])
      ..where(
        (() {
          Expression<bool> predicate = const Constant(true);
          if (status != null) {
            predicate = predicate & debts.status.equalsValue(status);
          }
          if (direction != null) {
            predicate = predicate & debts.direction.equalsValue(direction);
          }
          return predicate;
        })(),
      )
      ..groupBy([debts.id])
      ..orderBy([
        OrderingTerm.desc(debts.date),
        OrderingTerm.desc(debts.createdAt),
      ]);
    // Note: `row.readTable(debts)` is not supported on a selectOnly query,
    // so the Debt row is rebuilt column by column (grouping is by the
    // primary key, so every column is functionally dependent and exact).
    return query.map((row) {
      return DebtWithRemaining(
        debt: Debt(
          id: row.read(debts.id)!,
          direction: DebtDirection.values.byName(row.read(debts.direction)!),
          counterparty: row.read(debts.counterparty)!,
          amountMinor: row.read(debts.amountMinor)!,
          currencyCode: row.read(debts.currencyCode)!,
          date: row.read(debts.date)!,
          dueDate: row.read(debts.dueDate),
          status: DebtStatus.values.byName(row.read(debts.status)!),
          note: row.read(debts.note),
          createdAt: row.read(debts.createdAt)!,
          updatedAt: row.read(debts.updatedAt)!,
        ),
        paidMinor: row.read(paidSum) ?? 0,
      );
    }).watch();
  }

  /// Inserts a debt row and returns its generated UUID.
  ///
  /// [date]'s time component is stripped. Callers must validate the draft
  /// first (the debts service does).
  Future<String> createDebt({
    required DebtDirection direction,
    required String counterparty,
    required int amountMinor,
    required String currencyCode,
    required DateTime date,
    DateTime? dueDate,
    DebtStatus status = DebtStatus.open,
    String? note,
  }) async {
    final id = const Uuid().v4();
    await into(debts).insert(
      DebtsCompanion.insert(
        id: id,
        direction: direction,
        counterparty: counterparty,
        amountMinor: amountMinor,
        currencyCode: currencyCode,
        date: dateOnly(date),
        dueDate: Value(dueDate == null ? null : dateOnly(dueDate)),
        status: status,
        note: Value(note),
      ),
    );
    return id;
  }

  /// Rewrites the debt with [id] from [companion].
  ///
  /// [Debts.updatedAt] is always refreshed to now.
  Future<void> updateDebt(String id, DebtsCompanion companion) async {
    await (update(debts)..where((d) => d.id.equals(id))).write(
      companion.copyWith(updatedAt: Value(DateTime.now())),
    );
  }

  /// Sets the status of the debt with [id] (open/closed).
  Future<void> setDebtStatus(String id, DebtStatus status) async {
    await (update(debts)..where((d) => d.id.equals(id))).write(
      DebtsCompanion(status: Value(status), updatedAt: Value(DateTime.now())),
    );
  }

  /// Marks the debt with [id] closed (settled, kept for history).
  Future<void> closeDebt(String id) => setDebtStatus(id, DebtStatus.closed);

  /// Reopens the debt with [id].
  Future<void> reopenDebt(String id) => setDebtStatus(id, DebtStatus.open);

  /// Hard-deletes the debt with [id] and all of its payments in one
  /// transaction.
  Future<void> deleteDebt(String id) async {
    await transaction(() async {
      await (delete(debtPayments)..where((p) => p.debtId.equals(id))).go();
      await (delete(debts)..where((d) => d.id.equals(id))).go();
    });
  }

  /// Watches the payments of [debtId], newest date first.
  Stream<List<DebtPayment>> watchPayments(String debtId) {
    final query = select(debtPayments)
      ..where((p) => p.debtId.equals(debtId))
      ..orderBy([
        (p) => OrderingTerm.desc(p.date),
        (p) => OrderingTerm.desc(p.createdAt),
      ]);
    return query.watch();
  }

  /// One-shot fetch of the payments of [debtId], ordered like
  /// [watchPayments].
  Future<List<DebtPayment>> getPayments(String debtId) {
    final query = select(debtPayments)
      ..where((p) => p.debtId.equals(debtId))
      ..orderBy([
        (p) => OrderingTerm.desc(p.date),
        (p) => OrderingTerm.desc(p.createdAt),
      ]);
    return query.get();
  }

  /// One-shot fetch of the payment with [id]; null when missing.
  Future<DebtPayment?> getPayment(String id) {
    return (select(
      debtPayments,
    )..where((p) => p.id.equals(id))).getSingleOrNull();
  }

  /// Inserts a payment and returns its generated UUID.
  ///
  /// [amountMinor] is positive and denominated in the debt's currency;
  /// [date]'s time component is stripped. Callers must validate the draft
  /// first (the debts service does).
  Future<String> addPayment({
    required String debtId,
    required int amountMinor,
    required DateTime date,
    String? note,
    String? linkedTransactionId,
  }) async {
    final id = const Uuid().v4();
    await into(debtPayments).insert(
      DebtPaymentsCompanion.insert(
        id: id,
        debtId: debtId,
        amountMinor: amountMinor,
        date: dateOnly(date),
        note: Value(note),
        linkedTransactionId: Value(linkedTransactionId),
      ),
    );
    return id;
  }

  /// Rewrites the payment with [id] from [companion].
  Future<void> updatePayment(String id, DebtPaymentsCompanion companion) async {
    await (update(
      debtPayments,
    )..where((p) => p.id.equals(id))).write(companion);
  }

  /// Hard-deletes the payment with [id].
  Future<void> deletePayment(String id) async {
    await (delete(debtPayments)..where((p) => p.id.equals(id))).go();
  }

  /// Detaches every payment linked to [transactionId].
  ///
  /// This is the graceful-detach mechanism for the Phase 5 acceptance
  /// criterion: when a linked transaction is edited or soft-deleted, the
  /// debts feature calls this so the payment survives as a manual entry
  /// instead of dangling (see DECISIONS.md).
  Future<void> detachTransaction(String transactionId) async {
    await (update(debtPayments)
          ..where((p) => p.linkedTransactionId.equals(transactionId)))
        .write(const DebtPaymentsCompanion(linkedTransactionId: Value(null)));
  }
}
