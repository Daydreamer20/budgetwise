import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:budgetwise/features/reports/data/report_export_data.dart';
import 'package:budgetwise/features/reports/data/report_pdf.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'export_test_fixtures.dart';

ReportExportStrings _strings() => const ReportExportStrings(
  title: 'Spending report',
  summary: 'Summary',
  income: 'Income',
  expenses: 'Expenses',
  net: 'Net',
  category: 'Category',
  amount: 'Amount',
  share: 'Share',
  total: 'Total',
  insights: 'Insights',
  avgDaily: 'Daily average',
  biggestExpense: 'Biggest expense',
  topCategory: 'Top category',
  busiestDay: 'Busiest day',
  charts: 'Charts',
  comparison: 'Comparison',
  comparisonSubtitle: 'vs previous period',
  metric: 'Metric',
  current: 'Current',
  previous: 'Previous',
  change: 'Change',
  noChange: '—',
  uncategorized: 'Uncategorized',
  noData: 'No data for this period.',
);

/// A 1x1 transparent PNG standing in for a captured chart image.
Uint8List _tinyPng() => base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGA'
  'hKmMIQAAAABJRU5ErkJggg==',
);

void main() {
  setUpAll(() => initializeDateFormatting('en'));

  group('buildReportPdf', () {
    test('produces a non-empty PDF document', () async {
      final data = assembleSampleData();
      final document = buildReportPdf(
        data: data,
        chartImages: const {},
        strings: _strings(),
        locale: 'en',
      );
      final bytes = await document.save();
      expect(bytes, isNotEmpty);
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    });

    test('embeds chart images when provided', () async {
      final data = assembleSampleData();
      final images = {ReportChartSlot.donut: _tinyPng()};
      final withImages = await buildReportPdf(
        data: data,
        chartImages: images,
        strings: _strings(),
        locale: 'en',
      ).save();
      final withoutImages = await buildReportPdf(
        data: data,
        chartImages: const {},
        strings: _strings(),
        locale: 'en',
      ).save();
      // The embedded PNG grows the document.
      expect(withImages.length, greaterThan(withoutImages.length));
    });

    test('empty data still produces a valid PDF', () async {
      final document = buildReportPdf(
        data: ReportExportData.empty(periodLabel: 'All time'),
        chartImages: const {},
        strings: _strings(),
        locale: 'en',
      );
      final bytes = await document.save();
      expect(bytes, isNotEmpty);
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    });

    test('embedded subset fonts build and grow the document', () async {
      // The pdf package's built-in Helvetica has no ₱ glyph; the report
      // embeds subset Noto Sans TTFs so currency symbols render.
      Future<Uint8List> loadFont(String name) =>
          File('assets/fonts/$name').readAsBytes();
      final fonts = ReportPdfFonts(
        regular: await loadFont('NotoSansReport-Regular.ttf'),
        bold: await loadFont('NotoSansReport-Bold.ttf'),
        fallback: await loadFont('NotoSansReport-Arabic.ttf'),
      );
      expect(fonts.regular, isNotEmpty);
      expect(fonts.bold, isNotEmpty);
      expect(fonts.fallback, isNotEmpty);

      final data = assembleSampleData();
      final withFonts = await buildReportPdf(
        data: data,
        chartImages: const {},
        strings: _strings(),
        locale: 'en',
        fonts: fonts,
      ).save();
      final withoutFonts = await buildReportPdf(
        data: data,
        chartImages: const {},
        strings: _strings(),
        locale: 'en',
      ).save();
      expect(String.fromCharCodes(withFonts.take(5)), '%PDF-');
      // The embedded font travels inside the document.
      expect(withFonts.length, greaterThan(withoutFonts.length));
    });
  });
}
