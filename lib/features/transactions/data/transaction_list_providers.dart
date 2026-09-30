import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/accounts/data/accounts_providers.dart';
import 'package:budgetwise/features/transactions/domain/transaction_groups.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The months the transaction list has loaded, newest first.
///
/// Starts with the current month. The list never pulls the whole table at
/// once: older months are appended on demand via [loadOlder], and switching
/// months via [showMonth] discards the previously loaded range.
class LoadedMonths extends Notifier<List<DatePeriod>> {
  @override
  List<DatePeriod> build() => [monthlyPeriod(DateTime.now())];

  /// Shows [period], discarding any previously loaded months.
  void showMonth(DatePeriod period) {
    state = [period];
  }

  /// Appends the month before the oldest loaded month.
  void loadOlder() {
    state = [...state, previousMonthlyPeriod(state.last)];
  }
}

/// See [LoadedMonths].
final NotifierProvider<LoadedMonths, List<DatePeriod>> loadedMonthsProvider =
    NotifierProvider<LoadedMonths, List<DatePeriod>>(LoadedMonths.new);

/// All live transactions inside the loaded months, newest first.
///
/// The DAO window covers exactly the loaded range (`to` is exclusive, so
/// it is the day after the newest month ends). Reactive: adds, edits,
/// deletes and restores re-emit through the drift watch query.
final StreamProvider<List<Transaction>> pagedTransactionsProvider =
    StreamProvider<List<Transaction>>((ref) {
      final periods = ref.watch(loadedMonthsProvider);
      final oldest = periods.last;
      final newest = periods.first;
      return ref
          .watch(transactionsDaoProvider)
          .watchTransactions(from: oldest.start, to: dayAfter(newest.end));
    });

/// Day groups for the loaded months, newest day first.
final Provider<List<DayGroup>> dayGroupsProvider = Provider<List<DayGroup>>((
  ref,
) {
  final transactions = ref.watch(pagedTransactionsProvider).value ?? const [];
  return groupTransactionsByDay(transactions);
});

/// Per-currency income/expense totals for the newest loaded month only.
///
/// Transfers are excluded from the totals (see [summarizeByCurrency]).
final Provider<Map<String, SignedTotals>> currentMonthTotalsProvider =
    Provider<Map<String, SignedTotals>>((ref) {
      final transactions =
          ref.watch(pagedTransactionsProvider).value ?? const [];
      final period = ref.watch(loadedMonthsProvider).first;
      return summarizeByCurrency(
        transactions.where((t) => period.contains(t.occurredAt)),
      );
    });
