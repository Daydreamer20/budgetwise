import 'dart:typed_data';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/reports/data/report_export_data.dart';
import 'package:budgetwise/features/reports/data/report_export_providers.dart';
import 'package:budgetwise/features/reports/data/report_exporter.dart';
import 'package:budgetwise/features/reports/data/report_pdf.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:budgetwise/features/reports/data/transaction_csv.dart';
import 'package:budgetwise/features/reports/presentation/report_export_menu.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// Fake exporter: skips the real off-screen chart capture and records
/// what the menu asked to generate and share.
class FakeReportExporter extends ReportExporter {
  new();

  ReportExportData? pdfData;
  Map<ReportChartSlot, Uint8List>? pdfChartImages;
  ReportExportStrings? pdfStrings;
  String? pdfLocale;
  ReportPdfFonts? pdfFonts;
  Uint8List? sharedPdfBytes;
  String? sharedPdfFilename;
  String? sharedPdfSubject;
  String? sharedCsv;
  String? sharedCsvFilename;
  String? sharedCsvSubject;
  bool? pdfPrivacyEnabled;

  @override
  Future<Map<ReportChartSlot, Uint8List>> captureChartImages(
    BuildContext context,
  ) async => const {};

  @override
  Future<Uint8List> generatePdf({
    required ReportExportData data,
    required Map<ReportChartSlot, Uint8List> chartImages,
    required ReportExportStrings strings,
    required String locale,
    ReportPdfFonts? fonts,
    bool privacyEnabled = false,
  }) async {
    pdfData = data;
    pdfChartImages = chartImages;
    pdfStrings = strings;
    pdfLocale = locale;
    pdfFonts = fonts;
    pdfPrivacyEnabled = privacyEnabled;
    return Uint8List.fromList([1, 2, 3]);
  }

  @override
  Future<void> sharePdf(
    Uint8List bytes,
    String filename, {
    String? subject,
  }) async {
    sharedPdfBytes = bytes;
    sharedPdfFilename = filename;
    sharedPdfSubject = subject;
  }

  @override
  Future<void> shareCsv(String csv, String filename, {String? subject}) async {
    sharedCsv = csv;
    sharedCsvFilename = filename;
    sharedCsvSubject = subject;
  }
}

Future<AppDatabase> _pumpMenu(
  WidgetTester tester,
  FakeReportExporter fake,
) async {
  final db = openTestDatabase();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        reportExporterProvider.overrideWithValue(fake),
        reportsMonthStartDayProvider.overrideWithValue(1),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(appBar: AppBar(actions: const [ReportExportMenu()])),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return db;
}

Future<void> _chooseExport(WidgetTester tester, String itemKey) async {
  await tester.tap(find.byKey(const Key('reportsExportMenu')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key(itemKey)));
  await tester.pumpAndSettle();
}

void main() {
  group('ReportExportMenu', () {
    testWidgets('exports an empty report as PDF', (tester) async {
      final fake = FakeReportExporter();
      final db = await _pumpMenu(tester, fake);
      try {
        await _chooseExport(tester, 'reportsExportPdf');

        expect(fake.pdfData, isNotNull);
        // Empty database: no currency with data, so the export is the
        // one-page empty report.
        expect(fake.pdfData!.isEmpty, isTrue);
        expect(fake.pdfStrings!.title, 'Spending report');
        expect(fake.pdfLocale, isNotEmpty);
        // The menu loads the embedded subset fonts from assets.
        expect(fake.pdfFonts, isNotNull);
        expect(fake.pdfFonts!.regular, isNotEmpty);
        expect(fake.sharedPdfBytes, isNotNull);
        expect(fake.sharedPdfFilename, endsWith('.pdf'));
        expect(fake.sharedPdfFilename, startsWith('budgetwise-report-'));
        expect(fake.sharedPdfSubject, 'Spending report');
        // The progress dialog is dismissed.
        expect(find.byKey(const Key('reportsExportProgress')), findsNothing);
      } finally {
        await tester.pumpWidget(Container());
        await tester.pump(const Duration(milliseconds: 10));
        await db.close();
      }
    });

    testWidgets('exports filtered rows as CSV', (tester) async {
      final fake = FakeReportExporter();
      final db = await _pumpMenu(tester, fake);
      try {
        await _chooseExport(tester, 'reportsExportCsv');

        expect(fake.sharedCsv, isNotNull);
        expect(
          fake.sharedCsv,
          'id,date,type,amount_minor,currency,account,category,payee,note\n',
        );
        expect(fake.sharedCsvFilename, endsWith('.csv'));
        expect(fake.sharedCsvFilename, startsWith('budgetwise-transactions-'));
        expect(fake.sharedCsvSubject, 'Export as CSV');
        expect(find.byKey(const Key('reportsExportProgress')), findsNothing);
      } finally {
        await tester.pumpWidget(Container());
        await tester.pump(const Duration(milliseconds: 10));
        await db.close();
      }
    });

    test('export filenames carry the date', () {
      expect(
        pdfExportFilename(DateTime(2026, 10)),
        'budgetwise-report-2026-10-01.pdf',
      );
      expect(
        csvExportFilename(DateTime(2026, 1, 5)),
        'budgetwise-transactions-2026-01-05.csv',
      );
    });

    test('real exporter builds CSV from export data', () {
      const exporter = ReportExporter();
      final csv = exporter.buildCsv(
        const CsvExportData(rows: [], accountNames: {}, categoryNames: {}),
      );
      expect(
        csv,
        buildTransactionCsv(
          rows: const [],
          accountNames: const {},
          categoryNames: const {},
        ),
      );
    });
  });
}
