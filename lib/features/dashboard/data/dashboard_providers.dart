import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/accounts/data/accounts_providers.dart';
import 'package:budgetwise/features/setup/data/setup_providers.dart';
import 'package:budgetwise/features/transactions/domain/transaction_groups.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Number of transactions shown in the dashboard "recent" section.
const int recentTransactionLimit = 5;

/// The current reporting period, honoring the month-start-day setting from
/// the setup wizard (defaults to calendar months).
final Provider<DatePeriod> currentPeriodProvider = Provider<DatePeriod>(
  (ref) => monthlyPeriod(
    DateTime.now(),
    monthStartDay: ref.watch(monthStartDayProvider).value ?? 1,
  ),
);

/// Live transactions in the current period, newest first.
final StreamProvider<List<Transaction>> currentPeriodTransactionsProvider =
    StreamProvider<List<Transaction>>((ref) {
      final period = ref.watch(currentPeriodProvider);
      return ref
          .watch(transactionsDaoProvider)
          .watchTransactions(from: period.start, to: dayAfter(period.end));
    });

/// The N most recent transactions, newest first.
///
/// Capped at the database so the whole table is never pulled at once.
/// Reactive: adds, edits, deletes and restores re-emit through the drift
/// watch query.
final StreamProvider<List<Transaction>> recentTransactionsProvider =
    StreamProvider<List<Transaction>>((ref) {
      return ref
          .watch(transactionsDaoProvider)
          .watchTransactions(limit: recentTransactionLimit);
    });

/// Per-currency income/expense totals for the current period.
///
/// Transfers are excluded (see [summarizeByCurrency]); net is
/// income minus expenses.
final Provider<Map<String, SignedTotals>> dashboardTotalsProvider =
    Provider<Map<String, SignedTotals>>((ref) {
      final transactions =
          ref.watch(currentPeriodTransactionsProvider).value ?? const [];
      return summarizeByCurrency(transactions);
    });
