import 'dart:convert';
import 'dart:typed_data';

import 'package:budgetwise/features/reports/data/report_export_data.dart';
import 'package:budgetwise/features/reports/data/report_export_providers.dart';
import 'package:budgetwise/features/reports/data/report_pdf.dart';
import 'package:budgetwise/features/reports/data/transaction_csv.dart';
import 'package:budgetwise/features/reports/presentation/offscreen_chart_capture.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

/// Generates and shares report exports.
///
/// This class is the seam between the reports screen and the platform:
/// generation (pure Dart, unit-testable) goes through [buildReportPdf]
/// / [buildTransactionCsv], while capture and share touch the device.
/// Widget tests override [reportExporterProvider] with a fake to verify
/// the screen triggers generation without touching the platform.
class ReportExporter {
  /// Creates the exporter.
  const new();

  /// Renders the report charts off-screen and captures each as a PNG.
  ///
  /// See [captureReportChartImages] for the mechanics.
  Future<Map<ReportChartSlot, Uint8List>> captureChartImages(
    BuildContext context,
  ) => captureReportChartImages(context);

  /// Generates the report PDF bytes from [data] and [chartImages].
  ///
  /// [fonts] embeds subset TTFs so currency symbols like ₱ render; null
  /// falls back to the pdf package's built-in fonts.
  ///
  /// [privacyEnabled] masks every amount in the PDF body with the privacy
  /// mask; chart screenshots already mask themselves via the providers.
  Future<Uint8List> generatePdf({
    required ReportExportData data,
    required Map<ReportChartSlot, Uint8List> chartImages,
    required ReportExportStrings strings,
    required String locale,
    ReportPdfFonts? fonts,
    bool privacyEnabled = false,
  }) => buildReportPdf(
    data: data,
    chartImages: chartImages,
    strings: strings,
    locale: locale,
    fonts: fonts,
    privacyEnabled: privacyEnabled,
  ).save();

  /// Opens the platform share sheet with the PDF [bytes].
  ///
  /// The file travels as in-memory bytes (`XFile.fromData`); share_plus
  /// stages it in its own cache directory, so no storage permission or
  /// path_provider is needed. `fileNameOverrides` carries the filename
  /// because `XFile.fromData`'s name is ignored on mobile.
  Future<void> sharePdf(Uint8List bytes, String filename, {String? subject}) =>
      SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes, mimeType: 'application/pdf')],
          fileNameOverrides: [filename],
          subject: subject,
        ),
      );

  /// Builds the CSV text for [data].
  String buildCsv(CsvExportData data) => buildTransactionCsv(
    rows: data.rows,
    accountNames: data.accountNames,
    categoryNames: data.categoryNames,
  );

  /// Opens the platform share sheet with the CSV text.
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
}

/// The exporter the reports screen uses; overridden with a fake in
/// widget tests.
final Provider<ReportExporter> reportExporterProvider =
    Provider<ReportExporter>((ref) => const ReportExporter());

/// Filename for a PDF export, e.g. `budgetwise-report-2026-10-01.pdf`.
String pdfExportFilename(DateTime now) =>
    'budgetwise-report-${_dateStamp(now)}.pdf';

/// Filename for a CSV export, e.g. `budgetwise-transactions-2026-10-01.csv`.
String csvExportFilename(DateTime now) =>
    'budgetwise-transactions-${_dateStamp(now)}.csv';

String _dateStamp(DateTime now) {
  final month = now.month.toString().padLeft(2, '0');
  final day = now.day.toString().padLeft(2, '0');
  return '${now.year}-$month-$day';
}
