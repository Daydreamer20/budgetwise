import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:budgetwise/features/transactions/data/transactions_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';

/// Per-type totals over the current report window (the PDF summary's
/// source).
///
/// The same `ReportsDao.sumByType` aggregate the comparison card reads,
/// so the PDF summary always matches the on-screen figures.
final FutureProvider<List<TypeTotal>> reportTypeTotalsProvider =
    FutureProvider<List<TypeTotal>>((ref) {
      final dao = ref.watch(reportsDaoProvider);
      final window = ref.watch(reportWindowProvider);
      return dao.sumByType(ReportFilter(period: window));
    });

/// Filtered transaction rows plus display-name lookups for the CSV
/// export (PLAN.md K2).
///
/// The rows respect the current report filter and currency: income and
/// expense rows (the report filter's default types — transfers are
/// excluded, matching every report aggregate) in the report window and
/// the effective currency, oldest first. An empty selection (no currency
/// with data) yields no rows; the CSV still carries its header.
@immutable
class CsvExportData {
  /// Creates the CSV export data.
  const new({
    required this.rows,
    required this.accountNames,
    required this.categoryNames,
  });

  /// The filtered rows, oldest first.
  final List<Transaction> rows;

  /// Account id → display name.
  final Map<String, String> accountNames;

  /// Category id → display name.
  final Map<String, String> categoryNames;
}

/// The CSV export's rows for the current report filter + currency.
final FutureProvider<CsvExportData> reportCsvExportDataProvider =
    FutureProvider<CsvExportData>((ref) async {
      final db = ref.watch(appDatabaseProvider);
      final window = ref.watch(reportWindowProvider);
      final currency = ref.watch(effectiveReportCurrencyProvider);
      final rows = currency == null
          ? const <Transaction>[]
          : await db.transactionsDao.getTransactions(
              types: const {TransactionType.expense, TransactionType.income},
              from: window?.start,
              to: window == null ? null : dayAfter(window.end),
              currencyCode: currency,
            );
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
