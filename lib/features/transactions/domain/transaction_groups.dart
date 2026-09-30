import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:meta/meta.dart';

/// Signed income/expense accumulation in minor units of one currency.
///
/// Expenses are stored positive and negated via [netMinor]; both fields
/// are always non-negative.
@immutable
class SignedTotals {
  /// Creates totals with the given minor-unit sums.
  const new({this.incomeMinor = 0, this.expenseMinor = 0});

  /// Sum of income amounts in minor units.
  final int incomeMinor;

  /// Sum of expense amounts in minor units.
  final int expenseMinor;

  /// `income - expenses` in minor units (may be negative).
  int get netMinor => incomeMinor - expenseMinor;

  /// Adds two totals of the same currency.
  SignedTotals operator +(SignedTotals other) => SignedTotals(
    incomeMinor: incomeMinor + other.incomeMinor,
    expenseMinor: expenseMinor + other.expenseMinor,
  );
}

/// One calendar day of transactions with per-currency signed totals.
@immutable
class DayGroup {
  /// Creates a day group.
  const new({
    required this.date,
    required this.transactions,
    required this.totals,
  });

  /// The calendar day (local midnight).
  final DateTime date;

  /// The day's transactions, newest first.
  final List<Transaction> transactions;

  /// Signed totals keyed by ISO currency code.
  final Map<String, SignedTotals> totals;
}

/// Groups [transactions] by the calendar day of [Transaction.occurredAt],
/// newest day first.
///
/// Transactions within a day keep their input order (the DAO emits
/// occurredAt-descending, so they stay newest first). Days with no
/// transactions never appear.
List<DayGroup> groupTransactionsByDay(Iterable<Transaction> transactions) {
  final buckets = <DateTime, List<Transaction>>{};
  for (final transaction in transactions) {
    final day = dateOnly(transaction.occurredAt);
    (buckets[day] ??= []).add(transaction);
  }
  final days = buckets.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final day in days)
      DayGroup(
        date: day,
        transactions: List.unmodifiable(buckets[day]!),
        totals: summarizeByCurrency(buckets[day]!),
      ),
  ];
}

/// Sums income and expenses per ISO currency code.
///
/// Transfers are excluded: moving money between accounts is neither
/// income nor expense, so it must not inflate either total.
Map<String, SignedTotals> summarizeByCurrency(
  Iterable<Transaction> transactions,
) {
  final totals = <String, SignedTotals>{};
  for (final transaction in transactions) {
    switch (transaction.type) {
      case TransactionType.expense:
        totals.update(
          transaction.currencyCode,
          (t) => SignedTotals(
            incomeMinor: t.incomeMinor,
            expenseMinor: t.expenseMinor + transaction.amountMinor,
          ),
          ifAbsent: () => SignedTotals(expenseMinor: transaction.amountMinor),
        );
      case TransactionType.income:
        totals.update(
          transaction.currencyCode,
          (t) => SignedTotals(
            incomeMinor: t.incomeMinor + transaction.amountMinor,
            expenseMinor: t.expenseMinor,
          ),
          ifAbsent: () => SignedTotals(incomeMinor: transaction.amountMinor),
        );
      case TransactionType.transfer:
        break;
    }
  }
  return totals;
}
