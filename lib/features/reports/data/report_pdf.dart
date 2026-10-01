import 'dart:typed_data';

import 'package:budgetwise/core/money/money.dart';
import 'package:budgetwise/core/money/money_format.dart';
import 'package:budgetwise/features/reports/data/report_export_data.dart';
import 'package:budgetwise/features/reports/domain/period_comparison.dart';
import 'package:budgetwise/features/reports/domain/report_periods.dart';
import 'package:intl/intl.dart';
import 'package:meta/meta.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Identifies one chart image in the chart-image map passed to
/// [buildReportPdf].
enum ReportChartSlot {
  /// Spending-by-category donut.
  donut,

  /// Income-vs-expense grouped bars.
  bars,

  /// Daily-spend line.
  daily,

  /// Cumulative-spend-vs-budget overlay.
  budgetOverlay,

  /// Net-worth trend.
  netWorth,
}

/// The chart slots in the order they appear in the PDF.
const List<ReportChartSlot> reportChartSlotOrder = [
  ReportChartSlot.donut,
  ReportChartSlot.bars,
  ReportChartSlot.daily,
  ReportChartSlot.budgetOverlay,
  ReportChartSlot.netWorth,
];

/// Fonts embedded in the exported PDF.
///
/// The `pdf` package's built-in Helvetica has no glyphs for currency
/// symbols like ₱ (U+20B1), so the report PDF embeds subset Noto Sans
/// TTFs (see `assets/fonts/`). The bytes arrive from the presentation
/// layer (via rootBundle) so this file stays pure Dart; omitting the
/// fonts falls back to the pdf package's built-in fonts.
@immutable
class ReportPdfFonts {
  /// Creates the fonts.
  const new({required this.regular, required this.bold, this.fallback});

  /// Regular-weight TTF bytes.
  final Uint8List regular;

  /// Bold-weight TTF bytes.
  final Uint8List bold;

  /// Optional fallback TTF bytes for scripts the regular font lacks
  /// (e.g. the Arabic currency symbols د.إ / ر.س).
  final Uint8List? fallback;
}

/// Every localized string the PDF renders.
///
/// The PDF is user-facing output, so no string is hardcoded — the
/// presentation layer fills this from `AppLocalizations`, reusing the
/// same keys the on-screen cards use wherever the text matches.
@immutable
class ReportExportStrings {
  /// Creates the strings.
  const new({
    required this.title,
    required this.summary,
    required this.income,
    required this.expenses,
    required this.net,
    required this.category,
    required this.amount,
    required this.share,
    required this.total,
    required this.insights,
    required this.avgDaily,
    required this.biggestExpense,
    required this.topCategory,
    required this.busiestDay,
    required this.charts,
    required this.comparison,
    required this.comparisonSubtitle,
    required this.metric,
    required this.current,
    required this.previous,
    required this.change,
    required this.noChange,
    required this.uncategorized,
    required this.noData,
  });

  /// Document title ("Spending report").
  final String title;

  /// Summary section header.
  final String summary;

  /// Summary row: income.
  final String income;

  /// Summary row: expenses.
  final String expenses;

  /// Summary row: net.
  final String net;

  /// Category table column: category name.
  final String category;

  /// Table column: amount.
  final String amount;

  /// Category table column: share of spend.
  final String share;

  /// Totals row label.
  final String total;

  /// Insights section header.
  final String insights;

  /// Insight label: average daily spend.
  final String avgDaily;

  /// Insight label: biggest expense.
  final String biggestExpense;

  /// Insight label: top category.
  final String topCategory;

  /// Insight label: busiest day.
  final String busiestDay;

  /// Charts section header.
  final String charts;

  /// Comparison section header.
  final String comparison;

  /// Comparison subtitle, e.g. "MoM · Aug 1 – Aug 31, 2026".
  final String comparisonSubtitle;

  /// Comparison table column: metric name.
  final String metric;

  /// Comparison table column: current window.
  final String current;

  /// Comparison table column: comparison window.
  final String previous;

  /// Comparison table column: change.
  final String change;

  /// Placeholder when a change is undefined ("—").
  final String noChange;

  /// Label for uncategorized spend.
  final String uncategorized;

  /// Empty-report message.
  final String noData;
}

/// Builds the report PDF from [data].
///
/// The document mirrors the reports screen: title + period label, the
/// income/expense/net summary, the category breakdown table (the donut's
/// slices), the insights, the period comparison when active, and the
/// chart images rendered off-screen ([chartImages], PNG bytes per
/// [ReportChartSlot] — missing slots are skipped).
///
/// Pure Dart (the `pdf` package has no Flutter dependency): the money
/// formatting reuses [formatMoney], the same formatter the screen uses,
/// so figures render identically. Call `save()` on the returned document
/// to get the bytes.
///
/// An empty [data] ([ReportExportData.isEmpty]) still produces a valid
/// one-page document with the title, period, and the empty message.
///
/// [fonts] embeds subset TTFs so currency symbols like ₱ render; when
/// null the pdf package's built-in fonts are used (which lack those
/// glyphs).
pw.Document buildReportPdf({
  required ReportExportData data,
  required Map<ReportChartSlot, Uint8List> chartImages,
  required ReportExportStrings strings,
  required String locale,
  ReportPdfFonts? fonts,
  // When true every amount renders as the privacy mask (•••). Chart
  // screenshots are taken from the live cards, which already mask
  // themselves via the privacy providers.
  bool privacyEnabled = false,
}) {
  final document = pw.Document(title: '${strings.title} — ${data.periodLabel}');
  final money = _MoneyFormatter(
    locale: locale,
    currencyCode: data.currencyCode,
    privacyEnabled: privacyEnabled,
  );

  document.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      theme: fonts == null ? null : _pdfTheme(fonts),
      build: (context) {
        final content = <pw.Widget>[
          pw.Header(level: 0, text: strings.title),
          pw.Paragraph(text: data.periodLabel),
        ];
        if (data.isEmpty) {
          content.add(pw.Paragraph(text: strings.noData));
          return content;
        }
        content
          ..add(_sectionTitle(strings.summary))
          ..add(_summaryTable(data, strings, money))
          ..add(_sectionTitle(strings.category))
          ..add(_categoryTable(data, strings, money));
        final insights = data.insights;
        if (insights != null) {
          content
            ..add(_sectionTitle(strings.insights))
            ..add(_insightsSection(data, strings, money, locale));
        }
        final comparison = data.comparison;
        if (comparison != null) {
          content
            ..add(_sectionTitle(strings.comparison))
            ..add(pw.Paragraph(text: strings.comparisonSubtitle))
            ..add(_comparisonTable(comparison, strings, money));
        }
        final images = [
          for (final slot in reportChartSlotOrder)
            if (chartImages[slot] != null) chartImages[slot]!,
        ];
        if (images.isNotEmpty) {
          content.add(_sectionTitle(strings.charts));
          for (final bytes in images) {
            content.add(
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 12),
                child: pw.Image(pw.MemoryImage(bytes), width: double.infinity),
              ),
            );
          }
        }
        return content;
      },
    ),
  );
  return document;
}

/// Builds the PDF theme from the embedded [fonts].
pw.ThemeData _pdfTheme(ReportPdfFonts fonts) => pw.ThemeData.withFont(
  base: pw.Font.ttf(ByteData.sublistView(fonts.regular)),
  bold: pw.Font.ttf(ByteData.sublistView(fonts.bold)),
  fontFallback: fonts.fallback == null
      ? null
      : [pw.Font.ttf(ByteData.sublistView(fonts.fallback!))],
);

/// Formats minor-unit amounts with the app's money formatter.
///
/// When [privacyEnabled] every call returns the privacy mask instead of
/// the amount, so exported PDFs hide all figures in privacy mode.
class _MoneyFormatter {
  new({
    required this.locale,
    required this.currencyCode,
    this.privacyEnabled = false,
  });

  final String locale;
  final String currencyCode;
  final bool privacyEnabled;

  String call(int minorUnits) => privacyEnabled
      ? privacyMaskedAmount
      : formatMoney(
          Money(minorUnits: minorUnits, currencyCode: currencyCode),
          locale: locale,
        );
}

pw.Widget _sectionTitle(String text) => pw.Padding(
  padding: const pw.EdgeInsets.only(top: 16, bottom: 8),
  child: pw.Text(
    text,
    style: const pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
  ),
);

pw.Widget _keyValueTable(List<(String, String)> rows) => pw.Table(
  columnWidths: {
    0: const pw.FlexColumnWidth(2),
    1: const pw.FlexColumnWidth(3),
  },
  children: [
    for (final (label, value) in rows)
      pw.TableRow(
        children: [
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 4),
            child: pw.Text(label),
          ),
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 4),
            child: pw.Text(value, textAlign: pw.TextAlign.right),
          ),
        ],
      ),
  ],
);

pw.Widget _summaryTable(
  ReportExportData data,
  ReportExportStrings strings,
  _MoneyFormatter money,
) => _keyValueTable([
  (strings.income, money(data.summary.incomeMinor)),
  (strings.expenses, money(data.summary.expenseMinor)),
  (strings.net, money(data.summary.netMinor)),
]);

pw.Widget _categoryTable(
  ReportExportData data,
  ReportExportStrings strings,
  _MoneyFormatter money,
) {
  const headerStyle = pw.TextStyle(fontWeight: pw.FontWeight.bold);
  return pw.Table(
    border: pw.TableBorder.all(color: PdfColors.grey400),
    columnWidths: {
      0: const pw.FlexColumnWidth(3),
      1: const pw.FlexColumnWidth(2),
      2: const pw.FlexColumnWidth(),
    },
    children: [
      pw.TableRow(
        children: [
          _cell(strings.category, style: headerStyle),
          _cell(strings.amount, style: headerStyle, align: pw.TextAlign.right),
          _cell(strings.share, style: headerStyle, align: pw.TextAlign.right),
        ],
      ),
      for (final row in data.categoryRows)
        pw.TableRow(
          children: [
            _cell(row.categoryName),
            _cell(money(row.totalMinor), align: pw.TextAlign.right),
            _cell(
              _formatShare(row.shareBasisPoints),
              align: pw.TextAlign.right,
            ),
          ],
        ),
      pw.TableRow(
        children: [
          _cell(strings.total, style: headerStyle),
          _cell(
            money(data.expenseTotalMinor),
            style: headerStyle,
            align: pw.TextAlign.right,
          ),
          _cell(
            _formatShare(10000),
            style: headerStyle,
            align: pw.TextAlign.right,
          ),
        ],
      ),
    ],
  );
}

pw.Widget _cell(
  String text, {
  pw.TextStyle? style,
  pw.TextAlign align = pw.TextAlign.left,
}) => pw.Padding(
  padding: const pw.EdgeInsets.all(6),
  child: pw.Text(text, style: style, textAlign: align),
);

/// Formats basis points (10000 = 100%) with one decimal, integer math.
String _formatShare(int basisPoints) {
  final whole = basisPoints ~/ 100;
  final frac = (basisPoints % 100) ~/ 10;
  return '$whole.$frac%';
}

pw.Widget _insightsSection(
  ReportExportData data,
  ReportExportStrings strings,
  _MoneyFormatter money,
  String locale,
) {
  final insights = data.insights!;
  final dayFormat = DateFormat.yMMMd(locale);
  final biggest = insights.biggestExpense;
  final rows = <(String, String)>[
    (strings.avgDaily, money(insights.averageDailySpendMinor)),
  ];
  if (biggest != null) {
    final detail =
        biggest.payee ?? biggest.note ?? dayFormat.format(biggest.occurredAt);
    rows.add((
      strings.biggestExpense,
      '${money(biggest.amountMinor)} · $detail',
    ));
  }
  final top = insights.topCategory;
  if (top != null) {
    rows.add((
      strings.topCategory,
      '${top.categoryName ?? strings.uncategorized} · '
          '${money(top.totalMinor)}',
    ));
  }
  final busy = insights.busiestDay;
  if (busy != null) {
    rows.add((
      strings.busiestDay,
      '${dayFormat.format(busy.day)} · ${money(busy.totalMinor)}',
    ));
  }
  return _keyValueTable(rows);
}

pw.Widget _comparisonTable(
  PeriodComparisonView comparison,
  ReportExportStrings strings,
  _MoneyFormatter money,
) {
  const headerStyle = pw.TextStyle(fontWeight: pw.FontWeight.bold);
  String change(int? basisPoints) =>
      basisPoints == null ? strings.noChange : _formatChange(basisPoints);
  pw.TableRow row(String label, ComparisonRow figures) => pw.TableRow(
    children: [
      _cell(label),
      _cell(money(figures.currentMinor), align: pw.TextAlign.right),
      _cell(money(figures.previousMinor), align: pw.TextAlign.right),
      _cell(change(figures.changeBasisPoints), align: pw.TextAlign.right),
    ],
  );
  return pw.Table(
    border: pw.TableBorder.all(color: PdfColors.grey400),
    columnWidths: {
      0: const pw.FlexColumnWidth(2),
      1: const pw.FlexColumnWidth(2),
      2: const pw.FlexColumnWidth(2),
      3: const pw.FlexColumnWidth(2),
    },
    children: [
      pw.TableRow(
        children: [
          _cell(strings.metric, style: headerStyle),
          _cell(strings.current, style: headerStyle, align: pw.TextAlign.right),
          _cell(
            strings.previous,
            style: headerStyle,
            align: pw.TextAlign.right,
          ),
          _cell(strings.change, style: headerStyle, align: pw.TextAlign.right),
        ],
      ),
      row(strings.income, comparison.income),
      row(strings.expenses, comparison.expense),
      row(strings.net, comparison.net),
      for (final category in comparison.categories)
        pw.TableRow(
          children: [
            _cell(category.categoryName ?? strings.uncategorized),
            _cell(money(category.currentMinor), align: pw.TextAlign.right),
            _cell(money(category.previousMinor), align: pw.TextAlign.right),
            _cell(
              change(category.changeBasisPoints),
              align: pw.TextAlign.right,
            ),
          ],
        ),
    ],
  );
}

/// One-decimal percent from basis points, integer math (mirrors the
/// screen's `formatChangePercent`).
String _formatChange(int basisPoints) {
  final sign = basisPoints > 0 ? '+' : '';
  final whole = basisPoints ~/ 100;
  final frac = (basisPoints.abs() % 100) ~/ 10;
  return '$sign$whole.$frac%';
}

/// Human label for the comparison mode (the card's MoM/YoY toggle).
String comparisonModeLabel(
  ReportComparisonMode mode, {
  required String monthOverMonth,
  required String yearOverYear,
}) => switch (mode) {
  ReportComparisonMode.monthOverMonth => monthOverMonth,
  ReportComparisonMode.yearOverYear => yearOverYear,
};
