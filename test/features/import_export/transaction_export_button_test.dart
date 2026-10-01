import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/import_export/data/export_providers.dart';
import 'package:budgetwise/features/import_export/data/exporter.dart';
import 'package:budgetwise/features/import_export/presentation/transaction_export_button.dart';
import 'package:budgetwise/features/reports/data/report_export_providers.dart'
    show CsvExportData;
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// Fake exporter: records what the button asked to generate and share.
class FakeTransactionExporter extends TransactionExporter {
  new();

  CsvExportData? csvData;
  String? sharedCsv;
  String? sharedFilename;
  String? sharedSubject;
  bool failShare = false;

  @override
  String buildCsv(CsvExportData data) {
    csvData = data;
    return super.buildCsv(data);
  }

  @override
  Future<void> shareCsv(String csv, String filename, {String? subject}) async {
    if (failShare) throw StateError('share unavailable');
    sharedCsv = csv;
    sharedFilename = filename;
    sharedSubject = subject;
  }
}

Future<AppDatabase> _pumpButton(
  WidgetTester tester,
  FakeTransactionExporter fake,
) async {
  final db = openTestDatabase();
  final accountId = await db.accountsDao.createAccount(
    name: 'Checking',
    type: AccountType.cash,
    currencyCode: 'USD',
  );
  await db.transactionsDao.createTransaction(
    type: TransactionType.expense,
    amountMinor: 2500,
    currencyCode: 'USD',
    accountId: accountId,
    occurredAt: DateTime(2026, 9, 5),
    payee: 'Grocery',
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        transactionExporterProvider.overrideWithValue(fake),
        currentTransactionFilterProvider.overrideWithValue(
          ReportFilter(
            period: DatePeriod(
              start: DateTime(2026, 9),
              end: DateTime(2026, 9, 30),
            ),
          ),
        ),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          appBar: AppBar(actions: const [TransactionExportButton()]),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return db;
}

void main() {
  /// Runs a widget test against [TransactionExportButton], releasing the
  /// database when the test body finishes.
  ///
  /// Cleanup must happen inside the test body, in this order: unmount the
  /// widget tree (so Riverpod cancels its drift subscriptions, which makes
  /// drift schedule an internal zero-duration timer), elapse the fake clock
  /// (so that timer fires), then close the database. The test binding
  /// unmounts the tree again and checks for pending timers after the body
  /// returns, so leaving any of these steps out fails the test.
  void testExportButton(
    String description,
    FakeTransactionExporter Function() makeFake,
    Future<void> Function(WidgetTester tester, FakeTransactionExporter fake)
    body,
  ) {
    testWidgets(description, (tester) async {
      final fake = makeFake();
      final db = await _pumpButton(tester, fake);
      try {
        await body(tester, fake);
      } finally {
        await tester.pumpWidget(Container());
        await tester.pump(const Duration(milliseconds: 10));
        await db.close();
      }
    });
  }

  group('TransactionExportButton', () {
    testExportButton(
      'exports the filtered rows as CSV and shares the file',
      FakeTransactionExporter.new,
      (tester, fake) async {
        await tester.tap(find.byKey(const Key('transactionsExportCsv')));
        await tester.pumpAndSettle();

        expect(fake.csvData, isNotNull);
        expect(fake.csvData!.rows, hasLength(1));
        expect(fake.sharedCsv, contains('Grocery'));
        expect(fake.sharedCsv, contains('id,date,type,'));
        expect(fake.sharedFilename, startsWith('budgetwise-transactions-'));
        expect(fake.sharedFilename, endsWith('.csv'));
        expect(fake.sharedSubject, 'Export as CSV');
        // The progress dialog is dismissed.
        expect(
          find.byKey(const Key('transactionsExportProgress')),
          findsNothing,
        );
      },
    );

    testExportButton(
      'share failure surfaces a localized SnackBar',
      () => FakeTransactionExporter()..failShare = true,
      (tester, fake) async {
        await tester.tap(find.byKey(const Key('transactionsExportCsv')));
        await tester.pumpAndSettle();

        expect(find.text('Export failed. Please try again.'), findsOneWidget);
        expect(
          find.byKey(const Key('transactionsExportProgress')),
          findsNothing,
        );
      },
    );
  });
}
