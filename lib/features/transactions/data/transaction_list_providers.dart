import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/accounts/data/accounts_providers.dart';
import 'package:budgetwise/features/setup/data/setup_providers.dart';
import 'package:budgetwise/features/transactions/domain/transaction_groups.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

/// Id of the transaction shown in the right pane on two-pane layouts.
///
/// Held at app scope so the selection survives list rebuilds: inserts,
/// edits, month switches and "load older" all re-run the list providers
/// without touching this one. Narrow screens never read it — they open
/// the detail sheet instead.
final StateProvider<String?> selectedTransactionIdProvider =
    StateProvider<String?>((ref) => null);

/// The months the transaction list has loaded, newest first.
///
/// Starts with the current reporting month (honoring the month-start-day
/// setting). The list never pulls the whole table at once: older months
/// are appended on demand via [loadOlder], and switching months via
/// [showMonth] discards the previously loaded range.
class LoadedMonths extends Notifier<List<DatePeriod>> {
  /// Month-start day captured at build time, reused for paging.
  int _monthStartDay = 1;

  @override
  List<DatePeriod> build() {
    _monthStartDay = ref.watch(monthStartDayProvider).value ?? 1;
    return [monthlyPeriod(DateTime.now(), monthStartDay: _monthStartDay)];
  }

  /// Shows [period], discarding any previously loaded months.
  void showMonth(DatePeriod period) {
    state = [period];
  }

  /// Appends the month before the oldest loaded month.
  void loadOlder() {
    state = [
      ...state,
      previousMonthlyPeriod(state.last, monthStartDay: _monthStartDay),
    ];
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
