import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/accounts/domain/account_balance.dart';
import 'package:meta/meta.dart';

/// One line of an account statement: a transaction's effect on the
/// account plus the running balance after applying it.
///
/// The human-readable description is composed by the renderer from
/// [payee]/[note]/[type] (falling back to the localized type label), so
/// this value object stays machine-typed and localization-free.
@immutable
class StatementLine {
  /// Creates the statement line.
  const new({
    required this.date,
    required this.type,
    required this.amountMinor,
    required this.balanceMinor,
    this.payee,
    this.note,
  });

  /// The transaction's calendar date (local midnight).
  final DateTime date;

  /// Expense, income, or transfer.
  final TransactionType type;

  /// The transaction's balance effect in the account's currency:
  /// negative for expenses and transfer-outs, positive for income and
  /// transfer-ins. A transfer-out includes its fee; a cross-currency
  /// transfer-in carries the converted amount.
  final int amountMinor;

  /// The account balance after applying this line, in minor units.
  final int balanceMinor;

  /// Payee/description text; null when unset.
  final String? payee;

  /// Note text; null when unset.
  final String? note;
}

/// A per-account statement over a date period.
///
/// Pure Dart — no Flutter imports. Built by [buildAccountStatement] from
/// the account row and its ledger rows; the PDF generator and the tests
/// consume this value object.
@immutable
class AccountStatementData {
  /// Creates the statement data.
  const new({
    required this.accountName,
    required this.currencyCode,
    required this.period,
    required this.openingBalanceMinor,
    required this.lines,
    required this.closingBalanceMinor,
  });

  /// The account's display name.
  final String accountName;

  /// ISO 4217 code; every amount is in this currency.
  final String currencyCode;

  /// The inclusive statement period.
  final DatePeriod period;

  /// Balance at the start of [period] (end of the day before it).
  final int openingBalanceMinor;

  /// One line per in-period transaction touching the account, ascending
  /// by date (then row id for same-day determinism).
  final List<StatementLine> lines;

  /// Balance at the end of [period]; equals the last line's balance, or
  /// the opening balance when there are no lines.
  final int closingBalanceMinor;

  /// True when the period holds no transactions for the account.
  bool get isEmpty => lines.isEmpty;
}

/// Builds the statement of [account] over [period] from [transactions].
///
/// [transactions] may hold any superset of the account's rows (e.g. every
/// row up to the period end); rows that do not touch the account, are
/// soft-deleted, or predate the account's [Account.openingDate] are
/// ignored. Rows dated before [period] fold into the opening balance;
/// rows after [period] are ignored.
///
/// The per-row balance effect reuses [AccountBalance.of] on the single
/// row (minus the opening balance — the same delta derivation the
/// net-worth reconstruction uses), so transfer legs, fees, and
/// cross-currency conversions match the live balance math by
/// construction. When [period] covers every transaction date,
/// [AccountStatementData.closingBalanceMinor] converges to the account's
/// live balance.
AccountStatementData buildAccountStatement({
  required Account account,
  required Iterable<Transaction> transactions,
  required DatePeriod period,
}) {
  final openingDate = dateOnly(account.openingDate);
  final relevant =
      transactions.where((t) {
        if (t.deletedAt != null) return false;
        final isSource = t.accountId == account.id;
        final isDestination =
            t.type == TransactionType.transfer && t.toAccountId == account.id;
        return isSource || isDestination;
      }).toList()..sort((a, b) {
        final byDate = a.occurredAt.compareTo(b.occurredAt);
        return byDate != 0 ? byDate : a.id.compareTo(b.id);
      });

  var opening = account.openingBalanceMinor;
  var running = account.openingBalanceMinor;
  final lines = <StatementLine>[];
  for (final t in relevant) {
    final date = dateOnly(t.occurredAt);
    // Mirror the net-worth reconstruction: the account contributes
    // nothing before it was opened.
    if (date.isBefore(openingDate)) continue;
    // The leg delta, identical to the live balance computation.
    final delta =
        AccountBalance.of(account, [t]).minorUnits -
        account.openingBalanceMinor;
    if (date.isBefore(period.start)) {
      opening += delta;
      running += delta;
      continue;
    }
    // Sorted ascending: nothing later can fall back inside the period.
    if (date.isAfter(period.end)) break;
    running += delta;
    lines.add(
      StatementLine(
        date: date,
        type: t.type,
        amountMinor: delta,
        balanceMinor: running,
        payee: t.payee,
        note: t.note,
      ),
    );
  }
  return AccountStatementData(
    accountName: account.name,
    currencyCode: account.currencyCode,
    period: period,
    openingBalanceMinor: opening,
    lines: lines,
    closingBalanceMinor: running,
  );
}
