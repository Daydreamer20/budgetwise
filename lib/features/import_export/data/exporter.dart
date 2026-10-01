import 'dart:convert';
import 'dart:typed_data';

import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/features/import_export/data/statement_pdf.dart';
import 'package:budgetwise/features/import_export/domain/account_statement.dart';
import 'package:budgetwise/features/reports/data/report_export_providers.dart';
import 'package:budgetwise/features/reports/data/report_pdf.dart';
import 'package:budgetwise/features/reports/data/transaction_csv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

/// Generates and shares transaction exports (PLAN.md K2).
///
/// This class is the seam between the export UI and the platform:
/// generation (pure Dart, unit-testable) goes through [buildCsv] /
/// [buildStatementPdf], while the platform share sheet goes through the
/// share methods. Widget tests override [transactionExporterProvider]
/// with a fake to verify the UI triggers generation without touching
/// the platform.
class TransactionExporter {
  /// Creates the exporter.
  const new();

  /// Builds the CSV text for the filtered transaction rows.
  ///
  /// The rows come from the current transaction filter (the loaded month
  /// range, income + expense rows); the columns and escaping are the
  /// import format's, so the file re-imports losslessly through the
  /// import wizard.
  String buildCsv(CsvExportData data) => buildTransactionCsv(
    rows: data.rows,
    accountNames: data.accountNames,
    categoryNames: data.categoryNames,
  );

  /// Opens the platform share sheet with the CSV text.
  ///
  /// The file travels as in-memory bytes (`XFile.fromData`); share_plus
  /// stages it in its own cache directory, so no storage permission or
  /// path_provider is needed. `fileNameOverrides` carries the filename
  /// because `XFile.fromData`'s name is ignored on mobile.
  Future<void> shareCsv(String csv, String filename, {String? subject}) =>
      SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              Uint8List.fromList(utf8.encode(csv)),
              mimeType: 'text/csv',
            ),
          ],
          fileNameOverrides: [filename],
          subject: subject,
        ),
      );

  /// Generates the account-statement PDF bytes from [data].
  ///
  /// [typeLabel] localizes each row's type for the type column; [fonts]
  /// embeds subset TTFs so currency symbols like ₱ render; null falls
  /// back to the pdf package's built-in fonts. [privacyEnabled] masks
  /// every amount in the PDF body with the privacy mask.
  Future<Uint8List> generateStatementPdf({
    required AccountStatementData data,
    required StatementPdfStrings strings,
    required String periodLabel,
    required String locale,
    required String Function(TransactionType type) typeLabel,
    ReportPdfFonts? fonts,
    bool privacyEnabled = false,
  }) => buildStatementPdf(
    data: data,
    strings: strings,
    periodLabel: periodLabel,
    locale: locale,
    typeLabel: typeLabel,
    fonts: fonts,
    privacyEnabled: privacyEnabled,
  ).save();

  /// Opens the platform share sheet with the statement PDF [bytes].
  Future<void> sharePdf(Uint8List bytes, String filename, {String? subject}) =>
      SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes, mimeType: 'application/pdf')],
          fileNameOverrides: [filename],
          subject: subject,
        ),
      );
}

/// The exporter the transaction-list and statement UI use; overridden
/// with a fake in widget tests.
final Provider<TransactionExporter> transactionExporterProvider =
    Provider<TransactionExporter>((ref) => const TransactionExporter());

/// Filename for a transaction CSV export, e.g.
/// `budgetwise-transactions-2026-10-02.csv`.
String transactionsCsvFilename(DateTime now) =>
    'budgetwise-transactions-${_dateStamp(now)}.csv';

/// Filename for an account-statement PDF export, e.g.
/// `budgetwise-statement-cash-2026-10-02.pdf`.
///
/// The account name is slugified so the filename is filesystem-safe.
String statementPdfFilename(DateTime now, String accountName) =>
    'budgetwise-statement-${_slugify(accountName)}-${_dateStamp(now)}.pdf';

String _dateStamp(DateTime now) {
  final month = now.month.toString().padLeft(2, '0');
  final day = now.day.toString().padLeft(2, '0');
  return '${now.year}-$month-$day';
}

String _slugify(String name) {
  final slug = name
      .toLowerCase()
      .replaceAll(RegExp('[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  return slug.isEmpty ? 'account' : slug;
}
