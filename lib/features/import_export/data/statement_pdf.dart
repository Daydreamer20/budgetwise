import 'dart:typed_data';

import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/money/money.dart';
import 'package:budgetwise/core/money/money_format.dart';
import 'package:budgetwise/features/import_export/domain/account_statement.dart';
import 'package:budgetwise/features/reports/data/report_pdf.dart';
import 'package:intl/intl.dart';
import 'package:meta/meta.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Every localized string the statement PDF renders.
///
/// The PDF is user-facing output, so no string is hardcoded — the
/// presentation layer fills this from `AppLocalizations`.
@immutable
class StatementPdfStrings {
  /// Creates the strings.
  const new({
    required this.title,
    required this.account,
    required this.currency,
    required this.date,
    required this.description,
    required this.type,
    required this.amount,
    required this.balance,
    required this.openingBalance,
    required this.closingBalance,
    required this.noTransactions,
  });

  /// Document title, e.g. "Account statement".
  final String title;

  /// "Account" label for the header.
  final String account;

  /// "Currency" label for the header.
  final String currency;

  /// "Date" column header.
  final String date;

  /// "Description" column header.
  final String description;

  /// "Type" column header.
  final String type;

  /// "Amount" column header.
  final String amount;

  /// "Balance" column header.
  final String balance;

  /// "Opening balance" row label.
  final String openingBalance;

  /// "Closing balance" row label.
  final String closingBalance;

  /// Empty-period message.
  final String noTransactions;
}

/// Builds the account-statement PDF document from [data].
///
/// Pure Dart (the `pdf` package has no Flutter dependency): the money
/// formatting reuses [formatMoney], the same formatter the screen uses,
/// so figures render identically. Call `save()` on the returned document
/// to get the bytes.
///
/// [fonts] embeds subset TTFs so currency symbols like ₱ render; when
/// null the pdf package's built-in fonts are used (which lack those
/// glyphs). When [privacyEnabled] every amount renders as the privacy
/// mask instead of the figure.
///
/// [periodLabel] is the localized statement period (the same label the
/// period picker shows, e.g. via `reportRangeLabel`); [typeLabel]
/// localizes each row's [TransactionType] for the type column (the
/// description already carries the localized label when the row has no
/// payee/note; the column itself stays machine-typed in the data).
pw.Document buildStatementPdf({
  required AccountStatementData data,
  required StatementPdfStrings strings,
  required String periodLabel,
  required String locale,
  required String Function(TransactionType type) typeLabel,
  ReportPdfFonts? fonts,
  bool privacyEnabled = false,
}) {
  final document = pw.Document(title: '${strings.title} — ${data.accountName}');
  final money = _StatementMoneyFormatter(
    locale: locale,
    currencyCode: data.currencyCode,
    privacyEnabled: privacyEnabled,
  );
  final dayFormat = DateFormat.yMMMd(locale);

  document.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      theme: fonts == null ? null : _statementPdfTheme(fonts),
      build: (context) {
        final content = <pw.Widget>[
          pw.Header(level: 0, text: strings.title),
          pw.Paragraph(text: periodLabel),
          _keyValueTable([
            (strings.account, data.accountName),
            (strings.currency, data.currencyCode),
          ]),
          _balanceRow(strings.openingBalance, money(data.openingBalanceMinor)),
        ];
        if (data.isEmpty) {
          content.add(pw.Paragraph(text: strings.noTransactions));
        } else {
          content.add(_linesTable(data, strings, money, dayFormat, typeLabel));
        }
        content.add(
          _balanceRow(strings.closingBalance, money(data.closingBalanceMinor)),
        );
        return content;
      },
    ),
  );
  return document;
}

/// Builds the PDF theme from the embedded [fonts].
///
/// Mirrors the report PDF's theme construction so both exports embed the
/// same subset TTFs.
pw.ThemeData _statementPdfTheme(ReportPdfFonts fonts) => pw.ThemeData.withFont(
  base: pw.Font.ttf(ByteData.sublistView(fonts.regular)),
  bold: pw.Font.ttf(ByteData.sublistView(fonts.bold)),
  fontFallback: fonts.fallback == null
      ? null
      : [pw.Font.ttf(ByteData.sublistView(fonts.fallback!))],
);

/// Formats minor-unit amounts with the app's money formatter.
///
/// When [privacyEnabled] every call returns the privacy mask instead of
/// the amount, so exported statements hide all figures in privacy mode.
class _StatementMoneyFormatter {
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

pw.Widget _balanceRow(String label, String value) => pw.Padding(
  padding: const pw.EdgeInsets.only(top: 8, bottom: 8),
  child: pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    children: [
      pw.Text(label, style: const pw.TextStyle(fontWeight: pw.FontWeight.bold)),
      pw.Text(value, style: const pw.TextStyle(fontWeight: pw.FontWeight.bold)),
    ],
  ),
);

pw.Widget _linesTable(
  AccountStatementData data,
  StatementPdfStrings strings,
  _StatementMoneyFormatter money,
  DateFormat dayFormat,
  String Function(TransactionType type) typeLabel,
) {
  const headerStyle = pw.TextStyle(fontWeight: pw.FontWeight.bold);
  return pw.Table(
    border: pw.TableBorder.all(color: PdfColors.grey400),
    columnWidths: {
      0: const pw.FlexColumnWidth(2),
      1: const pw.FlexColumnWidth(4),
      2: const pw.FlexColumnWidth(2),
      3: const pw.FlexColumnWidth(2),
      4: const pw.FlexColumnWidth(2),
    },
    children: [
      pw.TableRow(
        children: [
          _cell(strings.date, style: headerStyle),
          _cell(strings.description, style: headerStyle),
          _cell(strings.type, style: headerStyle),
          _cell(strings.amount, style: headerStyle, align: pw.TextAlign.right),
          _cell(strings.balance, style: headerStyle, align: pw.TextAlign.right),
        ],
      ),
      for (final line in data.lines)
        pw.TableRow(
          children: [
            _cell(dayFormat.format(line.date)),
            _cell(line.payee ?? line.note ?? typeLabel(line.type)),
            _cell(typeLabel(line.type)),
            _cell(money(line.amountMinor), align: pw.TextAlign.right),
            _cell(money(line.balanceMinor), align: pw.TextAlign.right),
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
