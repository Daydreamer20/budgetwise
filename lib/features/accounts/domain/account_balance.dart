import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/money/money.dart';
import 'package:meta/meta.dart';

/// An account together with its derived balance.
@immutable
class AccountWithBalance {
  /// Creates the pair.
  const new({required this.account, required this.balance});

  /// The account row.
  final Account account;

  /// Derived balance in [Account.currencyCode].
  final Money balance;
}

/// Derives account balances from ledger rows (pure Dart, no I/O).
///
/// `balance = openingBalanceMinor + Σ signed transaction legs`, where:
/// - an expense on the account subtracts its amount;
/// - an income on the account adds its amount;
/// - a transfer out of the account subtracts `amount + fee`;
/// - a transfer into the account adds the amount, converted with
///   [Transaction.exchangeRate] when the transfer crosses currencies.
///
/// Invariants (violations throw [ArgumentError]):
/// - expense/income legs and transfer source legs are expressed in the
///   account's own currency ([Transaction.currencyCode] must equal
///   [Account.currencyCode]);
/// - a cross-currency transfer into the account requires a non-null
///   [Transaction.exchangeRate].
///
/// Soft-deleted rows ([Transaction.deletedAt]) are ignored, as are rows in
/// which the account appears in neither leg.
abstract final class AccountBalance {
  /// Computes the balance of [account] over [transactions].
  static Money of(Account account, Iterable<Transaction> transactions) {
    var total = account.openingBalanceMinor;
    for (final t in transactions) {
      if (t.deletedAt != null) continue;
      final isSource = t.accountId == account.id;
      final isDestination =
          t.type == TransactionType.transfer && t.toAccountId == account.id;
      if (!isSource && !isDestination) continue;
      switch (t.type) {
        case TransactionType.expense:
          _requireSameCurrency(account, t);
          total -= t.amountMinor;
        case TransactionType.income:
          _requireSameCurrency(account, t);
          total += t.amountMinor;
        case TransactionType.transfer:
          if (isSource) {
            _requireSameCurrency(account, t);
            total -= t.amountMinor + (t.transferFeeMinor ?? 0);
          }
          if (isDestination) {
            total += _incomingAmount(account, t);
          }
      }
    }
    return Money(minorUnits: total, currencyCode: account.currencyCode);
  }

  /// Converts [amountMinor] by the decimal [rate] — destination minor units
  /// per source minor unit — rounding half-up with exact integer arithmetic.
  ///
  /// [rate] must be a non-negative decimal string (e.g. `'0.585'`);
  /// anything else throws [FormatException]. Doubles are never involved.
  static int convertMinorUnits(int amountMinor, String rate) {
    final text = rate.trim();
    if (!RegExp(r'^\d+(\.\d+)?$').hasMatch(text)) {
      throw FormatException('Invalid exchange rate', rate);
    }
    final dot = text.indexOf('.');
    final BigInt numerator;
    final BigInt denominator;
    if (dot < 0) {
      numerator = BigInt.parse(text);
      denominator = BigInt.one;
    } else {
      final frac = text.substring(dot + 1);
      denominator = BigInt.from(10).pow(frac.length);
      final intPart = text.substring(0, dot);
      numerator = BigInt.parse('${intPart.isEmpty ? '0' : intPart}$frac');
    }
    // Round half-up: (2·amount·num + den) ÷ (2·den).
    final result =
        (BigInt.from(amountMinor) * numerator * BigInt.two + denominator) ~/
        (denominator * BigInt.two);
    return result.toInt();
  }

  static void _requireSameCurrency(Account account, Transaction t) {
    if (t.currencyCode != account.currencyCode) {
      throw ArgumentError(
        'Transaction ${t.id} is in ${t.currencyCode} but account '
        '${account.id} is in ${account.currencyCode}',
      );
    }
  }

  static int _incomingAmount(Account account, Transaction t) {
    if (t.currencyCode == account.currencyCode) return t.amountMinor;
    final rate = t.exchangeRate;
    if (rate == null) {
      throw ArgumentError(
        'Cross-currency transfer ${t.id} into ${account.id} '
        'needs an exchangeRate',
      );
    }
    return convertMinorUnits(t.amountMinor, rate);
  }
}
