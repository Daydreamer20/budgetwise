import 'package:budgetwise/core/database/daos/debts_dao.dart';
import 'package:budgetwise/core/database/tables/debts.dart';

/// Outstanding lent/borrowed totals for one currency (minor units).
class DebtOutstanding {
  /// Creates the totals.
  const new({this.lentMinor = 0, this.borrowedMinor = 0});

  /// Sum of remaining lent balances (money owed to the user).
  final int lentMinor;

  /// Sum of remaining borrowed balances (money the user owes).
  final int borrowedMinor;
}

/// Aggregates open debts into per-currency outstanding totals.
///
/// Only [DebtWithRemaining] rows for open debts should be passed in —
/// closed debts are excluded from the outstanding picture entirely.
/// Overpaid debts (negative remaining) contribute 0: an overpayment is a
/// bookkeeping surplus, not negative outstanding (see DECISIONS.md).
/// Amounts are integer minor units of the debt's currency; no FX is ever
/// applied (per-currency totals, the app-wide convention).
Map<String, DebtOutstanding> summarizeDebtsOutstanding(
  List<DebtWithRemaining> openDebts,
) {
  final totals = <String, DebtOutstanding>{};
  for (final entry in openDebts) {
    final debt = entry.debt;
    final remaining = entry.remainingMinor < 0 ? 0 : entry.remainingMinor;
    if (remaining == 0) {
      continue;
    }
    final current = totals[debt.currencyCode] ?? const DebtOutstanding();
    totals[debt.currencyCode] = debt.direction == DebtDirection.lent
        ? DebtOutstanding(
            lentMinor: current.lentMinor + remaining,
            borrowedMinor: current.borrowedMinor,
          )
        : DebtOutstanding(
            lentMinor: current.lentMinor,
            borrowedMinor: current.borrowedMinor + remaining,
          );
  }
  return totals;
}
