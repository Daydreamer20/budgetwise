import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/import_export/domain/account_statement.dart';
import 'package:budgetwise/features/reports/data/report_export_providers.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:budgetwise/features/reports/domain/report_filter_match.dart';
import 'package:budgetwise/features/transactions/data/transaction_list_providers.dart';
import 'package:budgetwise/features/transactions/data/transactions_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

/// The transaction list's current filter as a composite [ReportFilter]
/// (PLAN.md K2).
///
/// The transaction list carries no ad-hoc filters — its filter state is
/// the loaded month range ([LoadedMonths], newest first): the period
/// spans from the oldest loaded month's start to the newest loaded
/// month's end. Types default to income + expense, so transfers are
/// excluded — a single-row CSV cannot represent a transfer's two legs
/// and the import wizard rejects transfer rows, which keeps every
/// exported row re-importable (see DECISIONS.md).
final Provider<ReportFilter> currentTransactionFilterProvider =
    Provider<ReportFilter>((ref) {
      final months = ref.watch(loadedMonthsProvider);
      final oldest = months.last;
      final newest = months.first;
      return ReportFilter(
        period: DatePeriod(start: oldest.start, end: newest.end),
      );
    });

/// Filtered transaction rows plus display-name lookups for the CSV
/// export of the current transaction filter.
///
/// The DAO applies the coarse filters (types, date window); the full
/// composite filter ([matchesReportFilter] — account/category sets,
/// payee substring, soft-delete exclusion) applies in Dart over those
/// rows. Rows sort ascending by date, then id (the DAO's ordering), so
/// the CSV reads chronologically.
final FutureProvider<CsvExportData> transactionCsvExportDataProvider =
    FutureProvider<CsvExportData>((ref) async {
      final db = ref.watch(appDatabaseProvider);
      final filter = ref.watch(currentTransactionFilterProvider);
      final period = filter.period;
      final coarse = await db.transactionsDao.getTransactions(
        types: filter.types,
        from: period?.start,
        to: period == null ? null : dayAfter(period.end),
      );
      final rows = coarse.where((t) => matchesReportFilter(t, filter)).toList();
      final accounts = await ref.watch(reportsAccountsProvider.future);
      final expenseCategories = await ref.watch(
        categoriesStreamProvider(CategoryKind.expense).future,
      );
      final incomeCategories = await ref.watch(
        categoriesStreamProvider(CategoryKind.income).future,
      );
      return CsvExportData(
        rows: rows,
        accountNames: {for (final a in accounts) a.id: a.name},
        categoryNames: {
          for (final c in [...expenseCategories, ...incomeCategories])
            c.id: c.name,
        },
      );
    });

/// The account statement of one account over the current transaction
/// filter's period.
///
/// The provider assembles [AccountStatementData] from the account row
/// and every ledger row up to the period end (pre-period rows fold into
/// the opening balance); the statement PDF renders these exact figures,
/// so the PDF's numbers match the view model by construction.
final FutureProviderFamily<AccountStatementData, String>
accountStatementProvider = FutureProvider.family<AccountStatementData, String>((
  ref,
  accountId,
) async {
  final db = ref.watch(appDatabaseProvider);
  final period = ref.watch(currentTransactionFilterProvider).period;
  if (period == null) {
    throw StateError('Statement export requires a bounded period');
  }
  final account = await db.accountsDao.getAccount(accountId);
  if (account == null) {
    throw StateError('Unknown account $accountId');
  }
  // All rows up to the period end: the statement builder folds
  // pre-period rows into the opening balance. Transfers are included
  // (the running balance must reflect both legs).
  final rows = await db.transactionsDao.getTransactions(
    to: dayAfter(period.end),
  );
  return buildAccountStatement(
    account: account,
    transactions: rows,
    period: period,
  );
});
