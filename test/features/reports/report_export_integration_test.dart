import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/reports/data/report_export_data.dart';
import 'package:budgetwise/features/reports/data/report_export_providers.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:budgetwise/features/reports/data/transaction_csv.dart';
import 'package:budgetwise/features/reports/domain/report_periods.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// Seeds a PHP account, a USD account, income/expense categories, and
/// transactions in the current month-start-day month, plus rows the
/// export must exclude: a transfer, a USD expense, and a last-month
/// expense.
Future<void> _seedReportMonth(AppDatabase db) async {
  final cash = await db.accountsDao.createAccount(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'PHP',
  );
  final savings = await db.accountsDao.createAccount(
    name: 'Savings',
    type: AccountType.bank,
    currencyCode: 'PHP',
  );
  final wallet = await db.accountsDao.createAccount(
    name: 'Wallet',
    type: AccountType.cash,
    currencyCode: 'USD',
  );
  final food = await db.categoriesDao.createCategory(
    name: 'Food',
    kind: CategoryKind.expense,
  );
  final salary = await db.categoriesDao.createCategory(
    name: 'Salary',
    kind: CategoryKind.income,
  );

  final thisMonth = monthlyPeriod(dateOnly(DateTime.now()));
  final lastMonth = previousMonthlyPeriod(thisMonth);

  Future<void> tx({
    required TransactionType type,
    required int amountMinor,
    required DateTime occurredAt,
    String? accountId,
    String? categoryId,
    String currencyCode = 'PHP',
    String? toAccountId,
  }) => db.transactionsDao.createTransaction(
    type: type,
    amountMinor: amountMinor,
    currencyCode: currencyCode,
    accountId: accountId ?? cash,
    categoryId: categoryId,
    occurredAt: occurredAt,
    toAccountId: toAccountId,
  );

  // In-window rows.
  await tx(
    type: TransactionType.expense,
    amountMinor: 10000,
    occurredAt: thisMonth.start,
    categoryId: food,
  );
  await tx(
    type: TransactionType.income,
    amountMinor: 50000,
    occurredAt: dayAfter(thisMonth.start),
    categoryId: salary,
  );
  // Rows the export must exclude.
  await tx(
    type: TransactionType.transfer,
    amountMinor: 20000,
    occurredAt: thisMonth.start,
    toAccountId: savings,
  );
  await tx(
    type: TransactionType.expense,
    amountMinor: 3000,
    occurredAt: thisMonth.start,
    currencyCode: 'USD',
    accountId: wallet,
    categoryId: food,
  );
  await tx(
    type: TransactionType.expense,
    amountMinor: 4000,
    occurredAt: lastMonth.start,
    categoryId: food,
  );
}

void main() {
  group('report export providers (seeded database)', () {
    late AppDatabase db;
    late ProviderContainer container;

    setUp(() async {
      db = openTestDatabase();
      await _seedReportMonth(db);
      container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          reportsMonthStartDayProvider.overrideWithValue(1),
        ],
      );
      container.read(reportPeriodSelectionProvider.notifier).state =
          const ReportPeriodSelection(preset: ReportPeriodPreset.thisMonth);
      // Warm the currencies: effectiveReportCurrencyProvider reads the
      // currencies FutureProvider synchronously.
      await container.read(reportCurrenciesProvider.future);
    });

    tearDown(() {
      container.dispose();
      return db.close();
    });

    test('PDF summary matches the on-screen donut total', () async {
      final typeTotals = await container.read(reportTypeTotalsProvider.future);
      final donutView = await container.read(donutViewProvider.future);
      expect(donutView, isNotNull);
      expect(donutView!.totalMinor, 10000);

      final summary = ReportSummary.fromTypeTotals(
        typeTotals,
        currencyCode: 'PHP',
      );
      expect(summary.incomeMinor, 50000);
      // The transfer and the USD expense never reach the summary.
      expect(summary.expenseMinor, 10000);
      expect(summary.netMinor, 40000);
      // The PDF summary's expense equals the on-screen donut total.
      expect(summary.expenseMinor, donutView.totalMinor);
    });

    test('CSV rows are the filtered income/expense rows', () async {
      final data = await container.read(reportCsvExportDataProvider.future);
      expect(data.rows, hasLength(2));
      expect(
        data.rows.map((r) => r.type),
        everyElement(isIn([TransactionType.income, TransactionType.expense])),
      );
      expect(data.rows.map((r) => r.currencyCode), everyElement('PHP'));
      // Ascending by date, then id.
      expect(data.rows.first.amountMinor, 10000);
      expect(data.rows.last.amountMinor, 50000);
      expect(data.accountNames.values, contains('Cash'));
      expect(data.categoryNames.values, containsAll(['Food', 'Salary']));
    });

    test('CSV text carries the filtered rows with display names', () async {
      final data = await container.read(reportCsvExportDataProvider.future);
      final csv = buildTransactionCsv(
        rows: data.rows,
        accountNames: data.accountNames,
        categoryNames: data.categoryNames,
      );
      final lines = csv.trim().split('\n');
      expect(lines, hasLength(3));
      expect(
        lines[0],
        'id,date,type,amount_minor,currency,account,category,payee,note',
      );
      expect(lines[1], contains('expense,10000,PHP,Cash,Food'));
      expect(lines[2], contains('income,50000,PHP,Cash,Salary'));
    });
  });
}
