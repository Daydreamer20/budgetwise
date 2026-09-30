import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/features/accounts/domain/account_balance.dart';
import 'package:budgetwise/features/transactions/domain/transfer_math.dart';
import 'package:drift/drift.dart';
import 'package:meta/meta.dart';

/// Thrown when a [TransferRequest] fails validation.
///
/// Carries a plain-English message for logs and tests; UI layers map the
/// failure to a localized string before showing it.
class TransferValidationException implements Exception {
  /// Creates the exception with [message].
  const new(this.message);

  /// What failed validation.
  final String message;

  @override
  String toString() => 'TransferValidationException: $message';
}

/// The data needed to record a transfer between two accounts.
///
/// Amounts are integer minor units of the *source* account's currency;
/// [exchangeRate] is a decimal string of destination minor units per source
/// minor unit, required exactly when the two accounts use different
/// currencies. The fee is charged in the source currency and debited from
/// the source account on top of [amountMinor], matching
/// [AccountBalance.of].
@immutable
class TransferRequest {
  /// Creates a transfer request.
  const new({
    required this.amountMinor,
    required this.fromAccountId,
    required this.toAccountId,
    required this.occurredAt,
    this.exchangeRate,
    this.transferFeeMinor,
    this.payee,
    this.note,
  });

  /// Amount moved, in source-currency minor units; must be positive.
  final int amountMinor;

  /// Source account id.
  final String fromAccountId;

  /// Destination account id; must differ from [fromAccountId].
  final String toAccountId;

  /// User-facing date of the transfer.
  final DateTime occurredAt;

  /// Cross-currency rate, or null for same-currency transfers.
  final String? exchangeRate;

  /// Optional fee in source-currency minor units; must be non-negative.
  final int? transferFeeMinor;

  /// Optional payee free text.
  final String? payee;

  /// Optional note free text.
  final String? note;
}

/// Persists transfers.
///
/// A transfer is stored as a **single** [Transactions] row:
/// `accountId` = source, `toAccountId` = destination, `amountMinor` and
/// `currencyCode` in the source currency, `exchangeRate` set only for
/// cross-currency transfers, `transferFeeMinor` in the source currency.
/// Balance derivation ([AccountBalance.of]) treats it as an outflow of
/// `amountMinor + fee` from the source and an inflow of
/// `convertMinorUnits(amountMinor, exchangeRate)` to the destination.
///
/// Every public method runs validation and all database reads/writes
/// inside **one** Drift transaction, so a failure anywhere (invalid rate,
/// missing account, write error) leaves zero rows behind.
class TransferService {
  /// Creates the service on the given database.
  const new(this._db);

  final AppDatabase _db;

  /// Validates [request] and inserts the transfer row.
  ///
  /// Returns the new row's id. Throws [TransferValidationException] on
  /// invalid input (unknown or identical accounts, non-positive amount,
  /// negative fee, missing or malformed cross-currency rate, rate present
  /// on a same-currency transfer). Nothing is written when validation
  /// fails, and the write itself is atomic: any error before commit rolls
  /// the row back.
  Future<String> createTransfer(TransferRequest request) =>
      _db.transaction(() => _insert(request));

  /// Validates [request] and rewrites the transfer row with [id].
  ///
  /// Same validation and atomicity guarantees as [createTransfer].
  Future<void> updateTransfer(String id, TransferRequest request) =>
      _db.transaction(() => _update(id, request));

  Future<String> _insert(TransferRequest request) async {
    final accounts = await _loadAndValidate(request);
    return await _db.transactionsDao.createTransaction(
      type: TransactionType.transfer,
      amountMinor: request.amountMinor,
      currencyCode: accounts.from.currencyCode,
      accountId: accounts.from.id,
      occurredAt: request.occurredAt,
      toAccountId: accounts.to.id,
      exchangeRate: request.exchangeRate,
      transferFeeMinor: request.transferFeeMinor,
      payee: request.payee,
      note: request.note,
    );
  }

  Future<void> _update(String id, TransferRequest request) async {
    final accounts = await _loadAndValidate(request);
    await _db.transactionsDao.updateTransaction(
      id,
      TransactionsCompanion(
        type: const Value(TransactionType.transfer),
        amountMinor: Value(request.amountMinor),
        currencyCode: Value(accounts.from.currencyCode),
        accountId: Value(accounts.from.id),
        occurredAt: Value(request.occurredAt),
        toAccountId: Value(accounts.to.id),
        categoryId: const Value(null),
        exchangeRate: Value(request.exchangeRate),
        transferFeeMinor: Value(request.transferFeeMinor),
        payee: Value(request.payee),
        note: Value(request.note),
      ),
    );
  }

  /// Loads both accounts and validates [request] against them.
  ///
  /// Throws [TransferValidationException] as documented on
  /// [createTransfer]; callers run this inside the write transaction so
  /// the checks and the write are atomic.
  Future<({Account from, Account to})> _loadAndValidate(
    TransferRequest request,
  ) async {
    if (request.amountMinor <= 0) {
      throw TransferValidationException(
        'amountMinor must be positive, got ${request.amountMinor}',
      );
    }
    if (request.fromAccountId == request.toAccountId) {
      throw const TransferValidationException(
        'Transfer source and destination must be different accounts',
      );
    }
    final fee = request.transferFeeMinor;
    if (fee != null && fee < 0) {
      throw TransferValidationException(
        'transferFeeMinor must be non-negative, got $fee',
      );
    }
    final from = await _accountById(request.fromAccountId);
    final to = await _accountById(request.toAccountId);
    if (from == null) {
      throw TransferValidationException(
        'Unknown source account ${request.fromAccountId}',
      );
    }
    if (to == null) {
      throw TransferValidationException(
        'Unknown destination account ${request.toAccountId}',
      );
    }
    final rate = request.exchangeRate;
    if (from.currencyCode == to.currencyCode) {
      if (rate != null) {
        throw const TransferValidationException(
          'exchangeRate must be null for same-currency transfers',
        );
      }
    } else {
      if (rate == null) {
        throw const TransferValidationException(
          'exchangeRate is required for cross-currency transfers',
        );
      }
      if (!isValidExchangeRate(rate)) {
        throw TransferValidationException('Invalid exchange rate: $rate');
      }
      // Reuse the exact conversion the balance use case applies, so a
      // rate that cannot convert there is rejected here too.
      AccountBalance.convertMinorUnits(request.amountMinor, rate);
    }
    return (from: from, to: to);
  }

  Future<Account?> _accountById(String id) {
    return (_db.select(
      _db.accounts,
    )..where((a) => a.id.equals(id))).getSingleOrNull();
  }
}
