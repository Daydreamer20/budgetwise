import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/debts.dart';
import 'package:budgetwise/core/money/currency.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:drift/drift.dart';
import 'package:meta/meta.dart';

/// Thrown when a [DebtDraft] or [PaymentDraft] fails validation.
///
/// Carries a plain-English message for logs and tests; UI layers map the
/// failure to a localized string before showing it.
class DebtValidationException implements Exception {
  /// Creates the exception with [message].
  const new(this.message);

  /// What failed validation.
  final String message;

  @override
  String toString() => 'DebtValidationException: $message';
}

/// The data needed to create or update a person debt.
///
/// Amounts are integer minor units of [currencyCode]. The remaining
/// balance is always derived (principal − payments); it is never stored.
@immutable
class DebtDraft {
  /// Creates a debt draft.
  const new({
    required this.direction,
    required this.counterparty,
    required this.amountMinor,
    required this.currencyCode,
    required this.date,
    this.dueDate,
    this.note,
  });

  /// Lent (user is the creditor) or borrowed (user is the debtor).
  final DebtDirection direction;

  /// Who the debt is with; must be non-blank.
  final String counterparty;

  /// Original principal in minor units; must be positive.
  final int amountMinor;

  /// ISO 4217 currency code; must be supported.
  final String currencyCode;

  /// The date the debt was incurred (date-only).
  final DateTime date;

  /// Optional due date (date-only); null = no due date.
  final DateTime? dueDate;

  /// Free-form note.
  final String? note;
}

/// The data needed to record or edit a debt payment.
///
/// [amountMinor] is positive and denominated in the debt's currency — it
/// always reduces the remaining balance, for lent debts (money received
/// back) and borrowed debts (money repaid) alike. An optional
/// [linkedTransactionId] ties the entry to a real transaction, which
/// must exist, not be soft-deleted, and use the debt's currency.
@immutable
class PaymentDraft {
  /// Creates a payment draft.
  const new({
    required this.debtId,
    required this.amountMinor,
    required this.date,
    this.note,
    this.linkedTransactionId,
  });

  /// The debt this payment settles.
  final String debtId;

  /// Payment amount in minor units of the debt's currency; positive.
  final int amountMinor;

  /// The date the payment happened (date-only).
  final DateTime date;

  /// Free-form note.
  final String? note;

  /// The real transaction this payment is linked to; null = manual.
  final String? linkedTransactionId;
}

/// Persists person debts and their payments.
///
/// Modeled on the transfer, budget, and goals services: every public
/// method runs validation and all database reads/writes inside **one**
/// Drift transaction, so a failure anywhere leaves zero rows behind.
/// Throws [DebtValidationException] on invalid input.
///
/// Status is flipped explicitly via [closeDebt]/[reopenDebt] — it is
/// never derived from the balance, so a debt can be closed with a
/// nonzero remainder (forgiven remainder; see DECISIONS.md).
class DebtsService {
  /// Creates the service on the given database.
  const new(this._db);

  final AppDatabase _db;

  /// Validates [draft] and inserts the debt row.
  ///
  /// Returns the new row's id.
  Future<String> createDebt(DebtDraft draft) =>
      _db.transaction(() => _insertDebt(draft));

  /// Validates [draft] and rewrites the debt with [id].
  ///
  /// The currency is immutable once payments exist — payments are
  /// denominated in the debt's currency, so changing it would strand
  /// them (see DECISIONS.md).
  Future<void> updateDebt(String id, DebtDraft draft) =>
      _db.transaction(() => _updateDebt(id, draft));

  /// Marks the debt with [id] closed (settled, kept for history).
  ///
  /// Closing is allowed with any remaining balance — the remainder is
  /// treated as forgiven and stays on record as derived (principal −
  /// payments).
  Future<void> closeDebt(String id) =>
      _db.transaction(() => _setStatus(id, DebtStatus.closed));

  /// Reopens the debt with [id].
  Future<void> reopenDebt(String id) =>
      _db.transaction(() => _setStatus(id, DebtStatus.open));

  /// Hard-deletes the debt with [id] and all of its payments.
  Future<void> deleteDebt(String id) => _db.debtsDao.deleteDebt(id);

  /// Validates [draft] and inserts the payment.
  ///
  /// Returns the new row's id.
  Future<String> addPayment(PaymentDraft draft) =>
      _db.transaction(() => _insertPayment(draft));

  /// Validates [draft] and rewrites the payment with [id].
  ///
  /// The payment stays on its original debt — moving payments between
  /// debts is out of scope, so a draft naming a different debt is
  /// rejected.
  Future<void> updatePayment(String id, PaymentDraft draft) =>
      _db.transaction(() => _updatePayment(id, draft));

  /// Hard-deletes the payment with [id].
  Future<void> deletePayment(String id) => _db.debtsDao.deletePayment(id);

  Future<String> _insertDebt(DebtDraft draft) async {
    _validateDebtDraft(draft);
    return await _db.debtsDao.createDebt(
      direction: draft.direction,
      counterparty: draft.counterparty.trim(),
      amountMinor: draft.amountMinor,
      currencyCode: draft.currencyCode,
      date: dateOnly(draft.date),
      dueDate: draft.dueDate == null ? null : dateOnly(draft.dueDate!),
      note: _nullIfBlank(draft.note),
    );
  }

  Future<void> _updateDebt(String id, DebtDraft draft) async {
    final existing = await _loadDebt(id);
    _validateDebtDraft(draft);
    final payments = await _db.debtsDao.getPayments(id);
    if (payments.isNotEmpty && draft.currencyCode != existing.currencyCode) {
      throw const DebtValidationException(
        'Cannot change the currency of a debt that has payments',
      );
    }
    await _db.debtsDao.updateDebt(
      id,
      DebtsCompanion(
        direction: Value(draft.direction),
        counterparty: Value(draft.counterparty.trim()),
        amountMinor: Value(draft.amountMinor),
        currencyCode: Value(draft.currencyCode),
        date: Value(dateOnly(draft.date)),
        dueDate: Value(draft.dueDate == null ? null : dateOnly(draft.dueDate!)),
        note: Value(_nullIfBlank(draft.note)),
      ),
    );
  }

  Future<void> _setStatus(String id, DebtStatus status) async {
    await _loadDebt(id);
    await _db.debtsDao.setDebtStatus(id, status);
  }

  /// Validates the debt draft's field-level rules.
  void _validateDebtDraft(DebtDraft draft) {
    if (draft.counterparty.trim().isEmpty) {
      throw const DebtValidationException('Counterparty must not be blank');
    }
    if (draft.amountMinor <= 0) {
      throw DebtValidationException(
        'amountMinor must be positive, got ${draft.amountMinor}',
      );
    }
    if (!Currencies.isSupported(draft.currencyCode)) {
      throw DebtValidationException(
        'Unsupported currency code: ${draft.currencyCode}',
      );
    }
  }

  Future<String> _insertPayment(PaymentDraft draft) async {
    final debt = await _loadDebt(draft.debtId);
    await _validatePaymentDraft(draft, debt);
    return await _db.debtsDao.addPayment(
      debtId: draft.debtId,
      amountMinor: draft.amountMinor,
      date: dateOnly(draft.date),
      note: _nullIfBlank(draft.note),
      linkedTransactionId: draft.linkedTransactionId,
    );
  }

  Future<void> _updatePayment(String id, PaymentDraft draft) async {
    final existing = await _db.debtsDao.getPayment(id);
    if (existing == null) {
      throw DebtValidationException('Unknown payment $id');
    }
    if (existing.debtId != draft.debtId) {
      throw const DebtValidationException(
        'Payments cannot be moved between debts',
      );
    }
    final debt = await _loadDebt(draft.debtId);
    await _validatePaymentDraft(draft, debt);
    await _db.debtsDao.updatePayment(
      id,
      DebtPaymentsCompanion(
        amountMinor: Value(draft.amountMinor),
        date: Value(dateOnly(draft.date)),
        note: Value(_nullIfBlank(draft.note)),
        linkedTransactionId: Value(draft.linkedTransactionId),
      ),
    );
  }

  Future<Debt> _loadDebt(String debtId) async {
    final debt = await _db.debtsDao.getDebt(debtId);
    if (debt == null) {
      throw DebtValidationException('Unknown debt $debtId');
    }
    return debt;
  }

  /// Validates a payment draft against [debt].
  ///
  /// Overpayments are allowed — the remaining balance simply goes
  /// negative and the dashboard clamps it to 0 (see DECISIONS.md).
  Future<void> _validatePaymentDraft(PaymentDraft draft, Debt debt) async {
    if (draft.amountMinor <= 0) {
      throw DebtValidationException(
        'amountMinor must be positive, got ${draft.amountMinor}',
      );
    }
    final linkedId = draft.linkedTransactionId;
    if (linkedId != null) {
      final transaction = await (_db.select(
        _db.transactions,
      )..where((t) => t.id.equals(linkedId))).getSingleOrNull();
      if (transaction == null || transaction.deletedAt != null) {
        throw DebtValidationException(
          'Linked transaction $linkedId does not exist',
        );
      }
      if (transaction.currencyCode != debt.currencyCode) {
        throw DebtValidationException(
          'Linked transaction currency ${transaction.currencyCode} does '
          'not match debt currency ${debt.currencyCode}',
        );
      }
    }
  }
}

String? _nullIfBlank(String? value) {
  if (value == null || value.trim().isEmpty) {
    return null;
  }
  return value;
}
