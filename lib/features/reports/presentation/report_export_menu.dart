import 'dart:async';

import 'package:budgetwise/features/reports/data/report_export_data.dart';
import 'package:budgetwise/features/reports/data/report_export_providers.dart';
import 'package:budgetwise/features/reports/data/report_exporter.dart';
import 'package:budgetwise/features/reports/data/report_pdf.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:budgetwise/features/reports/presentation/report_period_picker.dart';
import 'package:budgetwise/features/security/data/privacy_providers.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The export entry point on the reports screen: a popup menu with
/// "Export as PDF" and "Export as CSV".
///
/// The menu reads the same Riverpod providers the charts render, so the
/// exports always describe the current report view (period, currency,
/// filters). Generation itself is pure Dart and unit-testable; the
/// platform share sheet goes through [ReportExporter], which widget
/// tests override with a fake.
class ReportExportMenu extends ConsumerWidget {
  /// Creates the export menu.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return PopupMenuButton<_ExportFormat>(
      key: const Key('reportsExportMenu'),
      icon: const Icon(Icons.ios_share),
      tooltip: l10n.reportsExportMenu,
      onSelected: (format) => unawaited(_startExport(context, ref, format)),
      itemBuilder: (context) => [
        PopupMenuItem<_ExportFormat>(
          key: const Key('reportsExportPdf'),
          value: _ExportFormat.pdf,
          child: _MenuRow(
            icon: Icons.picture_as_pdf_outlined,
            label: l10n.reportsExportPdf,
          ),
        ),
        PopupMenuItem<_ExportFormat>(
          key: const Key('reportsExportCsv'),
          value: _ExportFormat.csv,
          child: _MenuRow(
            icon: Icons.table_chart_outlined,
            label: l10n.reportsExportCsv,
          ),
        ),
      ],
    );
  }
}

/// One menu row: icon + localized label.
class _MenuRow extends StatelessWidget {
  const new({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(children: [Icon(icon), const SizedBox(width: 12), Text(label)]);
  }
}

enum _ExportFormat { pdf, csv }

/// Runs the export behind a modal progress indicator.
///
/// Failures surface as a localized SnackBar; the progress dialog is
/// always dismissed.
Future<void> _startExport(
  BuildContext context,
  WidgetRef ref,
  _ExportFormat format,
) async {
  final l10n = AppLocalizations.of(context)!;
  final locale = Localizations.localeOf(context).toLanguageTag();
  final navigator = Navigator.of(context, rootNavigator: true);
  final messenger = ScaffoldMessenger.of(context);
  final exporter = ref.read(reportExporterProvider);
  unawaited(
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ExportProgress(message: l10n.reportsExporting),
    ),
  );
  try {
    switch (format) {
      case _ExportFormat.pdf:
        await _exportPdf(
          ref: ref,
          exporter: exporter,
          l10n: l10n,
          locale: locale,
          overlayContext: context,
        );
      case _ExportFormat.csv:
        await _exportCsv(ref: ref, exporter: exporter, l10n: l10n);
    }
  } on Object {
    messenger.showSnackBar(SnackBar(content: Text(l10n.reportsExportFailed)));
  } finally {
    navigator.pop();
  }
}

/// Generates the report PDF from the current view models and shares it.
///
/// Every figure comes from the same providers the on-screen cards read
/// (period window, effective currency, donut/insights/comparison views),
/// so the PDF's numbers match the screen. An empty report (no currency
/// with data) still exports — a one-page PDF with the empty message.
Future<void> _exportPdf({
  required WidgetRef ref,
  required ReportExporter exporter,
  required AppLocalizations l10n,
  required String locale,
  required BuildContext overlayContext,
}) async {
  final window = ref.read(reportWindowProvider);
  final periodLabel = reportRangeLabel(window, locale, l10n);
  final currency = ref.read(effectiveReportCurrencyProvider);
  // The PDF body respects the same privacy mode as the screen.
  final privacyEnabled = ref.read(privacyModeProvider).value ?? false;

  late final ReportExportData data;
  late final ReportExportStrings strings;
  if (currency == null) {
    data = ReportExportData.empty(periodLabel: periodLabel);
    strings = _pdfStrings(l10n, comparisonSubtitle: '');
  } else {
    final typeTotals = await ref.read(reportTypeTotalsProvider.future);
    final donutView = await ref.read(donutViewProvider.future);
    final insightsView = await ref.read(insightsViewProvider.future);
    final comparisonView = await ref.read(periodComparisonViewProvider.future);
    // Warm the remaining chart providers so the off-screen capture
    // renders data on its first frame.
    await ref.read(incomeExpenseBarsViewProvider.future);
    await ref.read(dailySpendViewProvider.future);
    await ref.read(budgetOverlayViewProvider.future);
    await ref.read(netWorthTrendViewProvider.future);

    data = assembleReportExportData(
      currencyCode: currency,
      periodLabel: periodLabel,
      uncategorizedLabel: l10n.reportsUncategorized,
      typeTotals: typeTotals,
      donutView: donutView,
      insightsView: insightsView,
      comparisonView: comparisonView,
      comparisonPeriodLabel: comparisonView == null
          ? null
          : reportRangeLabel(comparisonView.comparisonPeriod, locale, l10n),
    );
    final modeLabel = comparisonView == null
        ? ''
        : comparisonModeLabel(
            comparisonView.mode,
            monthOverMonth: l10n.reportsCompareMoM,
            yearOverYear: l10n.reportsCompareYoY,
          );
    strings = _pdfStrings(
      l10n,
      comparisonSubtitle: data.comparisonPeriodLabel == null
          ? ''
          : '$modeLabel · ${data.comparisonPeriodLabel}',
    );
  }

  if (!overlayContext.mounted) return;
  final chartImages = await exporter.captureChartImages(overlayContext);
  final bytes = await exporter.generatePdf(
    data: data,
    chartImages: chartImages,
    strings: strings,
    locale: locale,
    fonts: await _loadPdfFonts(),
    privacyEnabled: privacyEnabled,
  );
  await exporter.sharePdf(
    bytes,
    pdfExportFilename(DateTime.now()),
    subject: strings.title,
  );
}

/// Loads the subset TTFs embedded in the exported PDF.
///
/// A missing or unreadable asset must never break the export: on any
/// failure the PDF falls back to the pdf package's built-in fonts.
Future<ReportPdfFonts?> _loadPdfFonts() async {
  try {
    Future<Uint8List> load(String name) async {
      final data = await rootBundle.load('assets/fonts/$name');
      return data.buffer.asUint8List();
    }

    return ReportPdfFonts(
      regular: await load('NotoSansReport-Regular.ttf'),
      bold: await load('NotoSansReport-Bold.ttf'),
      fallback: await load('NotoSansReport-Arabic.ttf'),
    );
  } on Object {
    return null;
  }
}

/// Builds the CSV of the filtered transaction rows and shares it.
Future<void> _exportCsv({
  required WidgetRef ref,
  required ReportExporter exporter,
  required AppLocalizations l10n,
}) async {
  final data = await ref.read(reportCsvExportDataProvider.future);
  final csv = exporter.buildCsv(data);
  await exporter.shareCsv(
    csv,
    csvExportFilename(DateTime.now()),
    subject: l10n.reportsExportCsv,
  );
}

/// Fills [ReportExportStrings] from [AppLocalizations], reusing the
/// on-screen cards' keys wherever the text matches.
ReportExportStrings _pdfStrings(
  AppLocalizations l10n, {
  required String comparisonSubtitle,
}) => ReportExportStrings(
  title: l10n.reportsExportPdfTitle,
  summary: l10n.reportsExportSummary,
  income: l10n.reportsIncome,
  expenses: l10n.reportsExpense,
  net: l10n.reportsExportNet,
  category: l10n.reportsExportCategory,
  amount: l10n.reportsExportAmount,
  share: l10n.reportsExportShare,
  total: l10n.reportsTotal,
  insights: l10n.reportsInsightsTitle,
  avgDaily: l10n.reportsInsightsAvgDaily,
  biggestExpense: l10n.reportsInsightsBiggestExpense,
  topCategory: l10n.reportsInsightsTopCategory,
  busiestDay: l10n.reportsInsightsBusiestDay,
  charts: l10n.reportsExportCharts,
  comparison: l10n.reportsCompareTitle,
  comparisonSubtitle: comparisonSubtitle,
  metric: l10n.reportsCompareMetric,
  current: l10n.reportsCompareCurrent,
  previous: l10n.reportsComparePrevious,
  change: l10n.reportsCompareChange,
  noChange: l10n.reportsCompareUndefined,
  uncategorized: l10n.reportsUncategorized,
  noData: l10n.reportsEmpty,
);

/// Modal progress indicator shown while an export generates.
class _ExportProgress extends StatelessWidget {
  const new({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('reportsExportProgress'),
      content: Row(
        children: [
          const CircularProgressIndicator(),
          const SizedBox(width: 16),
          Expanded(child: Text(message)),
        ],
      ),
    );
  }
}
