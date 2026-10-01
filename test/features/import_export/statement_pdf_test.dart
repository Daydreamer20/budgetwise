import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/import_export/data/statement_pdf.dart';
import 'package:budgetwise/features/import_export/domain/account_statement.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

StatementPdfStrings _strings() => const StatementPdfStrings(
  title: 'Account statement',
  account: 'Account',
  currency: 'Currency',
  date: 'Date',
  description: 'Description',
  type: 'Type',
  amount: 'Amount',
  balance: 'Balance',
  openingBalance: 'Opening balance',
  closingBalance: 'Closing balance',
  noTransactions: 'No transactions in this period.',
);

final _period = DatePeriod(
  start: DateTime(2026, 9),
  end: DateTime(2026, 9, 30),
);

AccountStatementData _data({List<StatementLine> lines = const []}) =>
    AccountStatementData(
      accountName: 'Checking',
      currencyCode: 'USD',
      period: _period,
      openingBalanceMinor: 100000,
      lines: lines,
      closingBalanceMinor: lines.isEmpty ? 100000 : lines.last.balanceMinor,
    );

StatementLine _line({
  required int amountMinor,
  required int balanceMinor,
  DateTime? date,
  TransactionType type = TransactionType.expense,
}) => StatementLine(
  date: date ?? DateTime(2026, 9, 2),
  type: type,
  amountMinor: amountMinor,
  balanceMinor: balanceMinor,
  payee: 'Coffee Shop',
  note: 'morning latte',
);

Future<Uint8List> _pdf(
  AccountStatementData data, {
  bool privacyEnabled = false,
}) => buildStatementPdf(
  data: data,
  strings: _strings(),
  periodLabel: 'Sep 2026',
  locale: 'en',
  typeLabel: (type) => type.name,
  privacyEnabled: privacyEnabled,
).save();

void main() {
  setUpAll(() => initializeDateFormatting('en'));

  group('buildStatementPdf', () {
    test('produces a PDF whose text carries the statement figures', () async {
      final data = _data(
        lines: [
          _line(amountMinor: 900000, balanceMinor: 1000000),
          _line(
            amountMinor: -2500,
            balanceMinor: 997500,
            date: DateTime(2026, 9, 3),
          ),
        ],
      );
      final bytes = await _pdf(data);

      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      final text = _pdfContentText(bytes);
      // Amounts carry the currency symbol and grouping separators; words
      // are emitted as separate text runs, so assertions use the exact
      // fragments the pdf package writes.
      expect(text, contains(r'$1,000.00'));
      expect(text, contains(r'$10,000.00'));
      expect(text, contains(r'$9,975.00'));
      expect(text, contains(r'$9,000.00'));
      expect(text, contains(r'-$25.00'));
      expect(text, contains('Checking'));
      expect(text, contains('Sep'));
      expect(text, contains('Coffee'));
    });

    test('empty statement shows the no-transactions message', () async {
      final text = _pdfContentText(await _pdf(_data()));

      expect(text, contains('transactions'));
      expect(text, contains('period.'));
      expect(text, contains(r'$1,000.00'));
    });

    test('privacyEnabled masks every amount in the PDF', () async {
      final data = _data(
        lines: [
          _line(amountMinor: 900000, balanceMinor: 1000000),
          _line(
            amountMinor: -2500,
            balanceMinor: 997500,
            date: DateTime(2026, 9, 3),
          ),
        ],
      );
      final plainText = _pdfContentText(await _pdf(data));
      final maskedText = _pdfContentText(
        await _pdf(data, privacyEnabled: true),
      );

      // Sanity: the plain PDF really carries the figures.
      expect(plainText, contains(r'$10,000.00'));
      // The masked PDF leaks no amount digits.
      for (final amount in [
        '1,000.00',
        '10,000.00',
        '9,975.00',
        '9,000.00',
        '25.00',
      ]) {
        expect(maskedText, isNot(contains(amount)), reason: amount);
      }
    });
  });
}

/// Extracts the raw text of every FlateDecode content stream in [bytes].
///
/// Same approach as the report PDF test: the pdf package compresses page
/// content, so figure assertions run on the decompressed text.
String _pdfContentText(Uint8List bytes) {
  final out = StringBuffer();
  for (final marker in ['stream\r\n'.codeUnits, 'stream\n'.codeUnits]) {
    var i = 0;
    while (true) {
      i = _indexOf(bytes, marker, i);
      if (i < 0) break;
      final start = i + marker.length;
      var end = _indexOf(bytes, '\nendstream'.codeUnits, start);
      if (end < 0) end = _indexOf(bytes, '\rendstream'.codeUnits, start);
      if (end < 0) break;
      var slice = bytes.sublist(start, end);
      if (end > 0 && bytes[end - 1] == 0x0d) {
        slice = bytes.sublist(start, end - 1);
      }
      try {
        out.write(latin1.decode(zlib.decode(slice)));
      } on Object {
        // Not a deflated stream (e.g. an embedded PNG); skip.
      }
      i = end;
    }
  }
  return out.toString();
}

int _indexOf(Uint8List haystack, List<int> needle, int from) {
  outer:
  for (var i = from; i + needle.length <= haystack.length; i++) {
    for (var j = 0; j < needle.length; j++) {
      if (haystack[i + j] != needle[j]) continue outer;
    }
    return i;
  }
  return -1;
}
