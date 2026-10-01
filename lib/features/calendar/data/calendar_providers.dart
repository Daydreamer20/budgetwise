import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/accounts/data/accounts_providers.dart';
import 'package:budgetwise/features/calendar/domain/calendar_heat.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter_riverpod/misc.dart';

/// Month offset from the current anchored month: 0 is the month
/// containing today, -1 the previous one. The UI never goes positive —
/// the calendar never shows a future month.
final StateProvider<int> calendarMonthOffsetProvider = StateProvider<int>(
  (ref) => 0,
);

/// The anchored month the calendar grid covers, honoring the user's
/// month-start day like the dashboard and the transaction list.
final Provider<DatePeriod> calendarMonthProvider = Provider<DatePeriod>((ref) {
  final offset = ref.watch(calendarMonthOffsetProvider);
  final monthStartDay = ref.watch(reportsMonthStartDayProvider);
  var month = monthlyPeriod(DateTime.now(), monthStartDay: monthStartDay);
  for (var i = 0; i < offset; i++) {
    month = nextMonthlyPeriod(month, monthStartDay: monthStartDay);
  }
  for (var i = 0; i > offset; i--) {
    month = previousMonthlyPeriod(month, monthStartDay: monthStartDay);
  }
  return month;
});

/// Per-day expense totals over the calendar month (the heat's source).
final FutureProvider<List<DayTotal>> calendarExpenseByDayProvider =
    FutureProvider<List<DayTotal>>((ref) {
      final dao = ref.watch(reportsDaoProvider);
      final month = ref.watch(calendarMonthProvider);
      return dao.sumByDay(
        ReportFilter(period: month, types: const {TransactionType.expense}),
      );
    });

/// Per-day income totals over the calendar month (drives the income dot).
final FutureProvider<List<DayTotal>> calendarIncomeByDayProvider =
    FutureProvider<List<DayTotal>>((ref) {
      final dao = ref.watch(reportsDaoProvider);
      final month = ref.watch(calendarMonthProvider);
      return dao.sumByDay(
        ReportFilter(period: month, types: const {TransactionType.income}),
      );
    });

/// Per-day transfer totals over the calendar month (drives the transfer
/// dot; transfers never feed the heat).
final FutureProvider<List<DayTotal>> calendarTransferByDayProvider =
    FutureProvider<List<DayTotal>>((ref) {
      final dao = ref.watch(reportsDaoProvider);
      final month = ref.watch(calendarMonthProvider);
      return dao.sumByDay(
        ReportFilter(period: month, types: const {TransactionType.transfer}),
      );
    });

/// The calendar month view model; null when no currency has data.
///
/// The heat, the dots, and the per-day totals all derive from the pure
/// [buildCalendarMonthView] — the grid widget only formats and lays out.
/// Shares the reports screen's currency selection, so the currency
/// switcher on either screen drives both.
final FutureProvider<CalendarMonthView?> calendarMonthViewProvider =
    FutureProvider<CalendarMonthView?>((ref) async {
      final month = ref.watch(calendarMonthProvider);
      final currency = ref.watch(effectiveReportCurrencyProvider);
      if (currency == null) return null;
      final expense = await ref.watch(calendarExpenseByDayProvider.future);
      final income = await ref.watch(calendarIncomeByDayProvider.future);
      final transfer = await ref.watch(calendarTransferByDayProvider.future);
      return buildCalendarMonthView(
        month: month,
        currencyCode: currency,
        expenseByDay: expense,
        incomeByDay: income,
        transferByDay: transfer,
      );
    });

/// Live transactions on one calendar day (local date), newest first — the
/// day sheet's source.
///
/// Soft-deleted rows are excluded, like everywhere else.
final StreamProviderFamily<List<Transaction>, DateTime>
calendarDayTransactionsProvider =
    StreamProvider.family<List<Transaction>, DateTime>((ref, day) {
      final d = dateOnly(day);
      return ref
          .watch(transactionsDaoProvider)
          .watchTransactions(from: d, to: dayAfter(d));
    });
