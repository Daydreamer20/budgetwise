import 'dart:io';

import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/features/import_export/domain/csv_decode.dart';
import 'package:budgetwise/features/import_export/domain/csv_detect.dart';
import 'package:budgetwise/features/import_export/domain/csv_parse.dart';
import 'package:budgetwise/features/import_export/domain/duplicate_hash.dart';
import 'package:budgetwise/features/import_export/domain/import_amounts.dart';
import 'package:budgetwise/features/import_export/domain/import_config.dart';
import 'package:budgetwise/features/import_export/domain/import_dates.dart';
import 'package:budgetwise/features/import_export/domain/import_row.dart';
import 'package:flutter_test/flutter_test.dart';

List<int> _fixtureBytes(String name) =>
    File('test/fixtures/import/$name').readAsBytesSync();

String _fixtureText(String name) => decodeImportBytes(_fixtureBytes(name));

List<List<String>> _fixtureRows(String name) {
  final text = _fixtureText(name);
  return parseCsvRows(
    text,
    fieldDelimiter: delimiterChar(detectDelimiter(text)),
  );
}

void main() {
  group('decodeImportBytes', () {
    test('strips a UTF-8 BOM', () {
      final text = _fixtureText('bank_b.csv');
      expect(text.startsWith('Buchungsdatum'), isTrue);
      expect(text.contains('ï»¿'), isFalse);
    });

    test('falls back to latin-1 for non-UTF-8 bytes', () {
      final text = _fixtureText('bank_d_latin1.csv');
      // The fixture contains a latin-1 encoded 'é'.
      expect(text.contains('Ã©'), isFalse);
      expect(text.contains('é'), isTrue);
    });

    test('normalizes CRLF line endings', () {
      final text = _fixtureText('bank_c.csv');
      expect(text.contains('\r'), isFalse);
    });
  });

  group('detectDelimiter', () {
    test('comma', () {
      expect(detectDelimiter(_fixtureText('bank_a.csv')), CsvDelimiter.comma);
    });

    test('semicolon', () {
      expect(
        detectDelimiter(_fixtureText('bank_b.csv')),
        CsvDelimiter.semicolon,
      );
    });

    test('tab', () {
      expect(detectDelimiter(_fixtureText('bank_e.tsv')), CsvDelimiter.tab);
    });
  });

  group('parseCsvRows', () {
    test('keeps a quoted comma inside one field', () {
      final rows = _fixtureRows('bank_a.csv');
      expect(rows.length, 5); // header + 4 data rows
      expect(rows[3][1], 'Coffee Shop, Downtown');
    });

    test('handles escaped quotes and quoted delimiters', () {
      final rows = _fixtureRows('bank_b.csv');
      expect(rows.length, 5); // header + 4 data rows
      expect(rows[3][1], 'Restaurant "Zum Löwen"');
      expect(rows[4][1], 'Überweisung; Miete Oktober');
    });

    test('rejects a multi-character delimiter', () {
      expect(
        () => parseCsvRows('a,b', fieldDelimiter: ',,'),
        throwsA(isA<ImportParseException>()),
      );
    });
  });

  group('parseImportAmount', () {
    int parse(
      String raw, {
      DecimalSeparator decimal = DecimalSeparator.dot,
      ThousandsSeparator thousands = ThousandsSeparator.comma,
    }) => parseImportAmount(
      raw,
      decimalSeparator: decimal,
      thousandsSeparator: thousands,
      currencyCode: 'USD',
    );

    test('parses decimals exactly (never double)', () {
      expect(parse('12.50'), 1250);
      expect(parse('1,234.56'), 123456);
      expect(parse('-84.32'), -8432);
      expect(parse('0.07'), 7);
      expect(parse('0.1'), 10);
    });

    test('handles european separators', () {
      expect(
        parse(
          '1.234,56',
          decimal: DecimalSeparator.comma,
          thousands: ThousandsSeparator.dot,
        ),
        123456,
      );
      expect(
        parse(
          '12,50',
          decimal: DecimalSeparator.comma,
          thousands: ThousandsSeparator.none,
        ),
        1250,
      );
    });

    test('rejects identical decimal and thousands separators', () {
      expect(
        () => parse('12,50', decimal: DecimalSeparator.comma),
        throwsA(isA<FormatException>()),
      );
    });

    test('handles space thousands separators including NBSP', () {
      expect(
        parse(
          '1 234,56',
          decimal: DecimalSeparator.comma,
          thousands: ThousandsSeparator.space,
        ),
        123456,
      );
      expect(
        parse(
          '1\u00A0234,56',
          decimal: DecimalSeparator.comma,
          thousands: ThousandsSeparator.space,
        ),
        123456,
      );
    });

    test('handles parenthesized negatives and currency symbols', () {
      expect(parse('(12.50)'), -1250);
      expect(parse(r'$1,234.56'), 123456);
      expect(
        parse(
          '1.234,56 €',
          decimal: DecimalSeparator.comma,
          thousands: ThousandsSeparator.dot,
        ),
        123456,
      );
    });

    test('rejects malformed input', () {
      expect(() => parse(''), throwsA(isA<FormatException>()));
      expect(() => parse('abc'), throwsA(isA<FormatException>()));
      expect(() => parse('12.34.56'), throwsA(isA<FormatException>()));
    });
  });

  group('parseImportMinorUnits', () {
    int parse(String raw) => parseImportMinorUnits(
      raw,
      thousandsSeparator: ThousandsSeparator.comma,
    );

    test('parses plain integers', () {
      expect(parse('1250'), 1250);
      expect(parse('-8432'), -8432);
      expect(parse('+42'), 42);
      expect(parse('1,250'), 1250);
    });

    test('rejects decimals and garbage', () {
      expect(() => parse('12.50'), throwsA(isA<FormatException>()));
      expect(() => parse('abc'), throwsA(isA<FormatException>()));
      expect(() => parse(''), throwsA(isA<FormatException>()));
    });
  });

  group('parseImportDate', () {
    test('parses supported formats', () {
      expect(
        parseImportDate('2026-10-01', ImportDateFormats.iso),
        DateTime(2026, 10),
      );
      expect(parseImportDate('01.10.2026', 'dd.MM.yyyy'), DateTime(2026, 10));
      expect(
        parseImportDate('10/01/2026', ImportDateFormats.us),
        DateTime(2026, 10),
      );
      expect(parseImportDate('01-10-2026', 'dd-MM-yyyy'), DateTime(2026, 10));
    });

    test('strips a trailing time component', () {
      expect(
        parseImportDate('2026-10-01 14:30:00', ImportDateFormats.iso),
        DateTime(2026, 10),
      );
    });

    test('rejects dates intl would silently roll over', () {
      // intl parses '13/45/2026' with dd/MM/yyyy as 2029-09-13.
      expect(
        () => parseImportDate('13/45/2026', 'dd/MM/yyyy'),
        throwsA(isA<FormatException>()),
      );
      // intl parses '2026/10/01' with dd/MM/yyyy as year 7.
      expect(
        () => parseImportDate('2026/10/01', 'dd/MM/yyyy'),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => parseImportDate('2026-13-01', ImportDateFormats.iso),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => parseImportDate('', ImportDateFormats.iso),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('mapImportRow', () {
    const signedConfig = ImportConfig(
      hasHeader: false,
      dateColumn: 0,
      amountColumn: 2,
      payeeColumn: 1,
    );

    test('maps a signed-amount row', () {
      final row = mapImportRow(
        cells: ['2026-09-28', 'Whole Foods Market', '-84.32'],
        config: signedConfig,
        currencyCode: 'USD',
        sourceIndex: 0,
      );
      expect(row.errors, isEmpty);
      final draft = row.draft!;
      expect(draft.date, DateTime(2026, 9, 28));
      expect(draft.type, TransactionType.expense);
      expect(draft.amountMinor, 8432);
      expect(draft.payee, 'Whole Foods Market');
    });

    test('positive signed amount maps to income', () {
      final row = mapImportRow(
        cells: ['2026-09-29', 'Salary Deposit', '2500.00'],
        config: signedConfig,
        currencyCode: 'USD',
        sourceIndex: 1,
      );
      expect(row.errors, isEmpty);
      expect(row.draft!.type, TransactionType.income);
      expect(row.draft!.amountMinor, 250000);
    });

    test('blank rows are skipped silently', () {
      final row = mapImportRow(
        cells: ['', '  ', ''],
        config: signedConfig,
        currencyCode: 'USD',
        sourceIndex: 2,
      );
      expect(row.isBlank, isTrue);
      expect(row.errors, isEmpty);
      expect(row.draft, isNull);
    });

    test('reports empty date, invalid amount, zero amount', () {
      final emptyDate = mapImportRow(
        cells: ['', 'Payee', '1.00'],
        config: signedConfig,
        currencyCode: 'USD',
        sourceIndex: 0,
      );
      expect(emptyDate.errors, contains(ImportRowError.emptyDate));

      final badAmount = mapImportRow(
        cells: ['2026-09-28', 'Payee', 'abc'],
        config: signedConfig,
        currencyCode: 'USD',
        sourceIndex: 0,
      );
      expect(badAmount.errors, contains(ImportRowError.invalidAmount));

      final zero = mapImportRow(
        cells: ['2026-09-28', 'Payee', '0.00'],
        config: signedConfig,
        currencyCode: 'USD',
        sourceIndex: 0,
      );
      expect(zero.errors, contains(ImportRowError.zeroAmount));
    });

    test('maps debit/credit columns', () {
      const config = ImportConfig(
        hasHeader: false,
        dateColumn: 0,
        signConvention: SignConvention.debitCredit,
        debitColumn: 2,
        creditColumn: 3,
        payeeColumn: 1,
      );
      final debit = mapImportRow(
        cells: ['09/28/2026', 'Store', '12.50', ''],
        config: config.copyWith(dateFormatPattern: ImportDateFormats.us),
        currencyCode: 'USD',
        sourceIndex: 0,
      );
      expect(debit.errors, isEmpty);
      expect(debit.draft!.type, TransactionType.expense);
      expect(debit.draft!.amountMinor, 1250);

      final credit = mapImportRow(
        cells: ['09/28/2026', 'Employer', '', '2000.00'],
        config: config.copyWith(dateFormatPattern: ImportDateFormats.us),
        currencyCode: 'USD',
        sourceIndex: 1,
      );
      expect(credit.errors, isEmpty);
      expect(credit.draft!.type, TransactionType.income);

      final ambiguous = mapImportRow(
        cells: ['09/28/2026', 'X', '1.00', '2.00'],
        config: config.copyWith(dateFormatPattern: ImportDateFormats.us),
        currencyCode: 'USD',
        sourceIndex: 2,
      );
      expect(ambiguous.errors, contains(ImportRowError.ambiguousAmount));
    });

    test('maps type-column values', () {
      const config = ImportConfig(
        hasHeader: false,
        dateColumn: 0,
        signConvention: SignConvention.positive,
        amountColumn: 3,
        typeSource: ImportTypeSource.column,
        typeColumn: 2,
        payeeColumn: 1,
      );
      final mapped = config.copyWith(
        typeValueMap: const {
          'OUT': TransactionType.expense,
          'IN': TransactionType.income,
        },
      );
      final out = mapImportRow(
        cells: ['2026/09/28', 'Store', 'OUT', '500'],
        config: mapped.copyWith(dateFormatPattern: 'yyyy/MM/dd'),
        currencyCode: 'USD',
        sourceIndex: 0,
      );
      expect(out.errors, isEmpty);
      expect(out.draft!.type, TransactionType.expense);

      final unmapped = mapImportRow(
        cells: ['2026/09/28', 'Store', '??', '500'],
        config: mapped.copyWith(dateFormatPattern: 'yyyy/MM/dd'),
        currencyCode: 'USD',
        sourceIndex: 1,
      );
      expect(unmapped.errors, contains(ImportRowError.unmappedType));
    });

    test('rejects transfer types', () {
      const config = ImportConfig(
        hasHeader: false,
        dateColumn: 0,
        signConvention: SignConvention.positive,
        amountColumn: 3,
        typeSource: ImportTypeSource.column,
        typeColumn: 2,
      );
      final row = mapImportRow(
        cells: ['2026-09-28', 'X', 'transfer', '500'],
        config: config.copyWith(
          typeValueMap: {'transfer': TransactionType.transfer},
        ),
        currencyCode: 'USD',
        sourceIndex: 0,
      );
      expect(row.errors, contains(ImportRowError.transferNotSupported));
    });

    test('maps the whole bank_a fixture', () {
      final rows = _fixtureRows('bank_a.csv');
      final config = ImportConfig.suggestForHeaders(rows.first);
      expect(config.dateColumn, 0);
      expect(config.amountColumn, 2);
      expect(config.payeeColumn, 1);
      final data = rows.sublist(1).asMap().entries.map((entry) {
        return mapImportRow(
          cells: entry.value,
          config: config,
          currencyCode: 'USD',
          sourceIndex: entry.key,
        );
      }).toList();
      expect(data.every((r) => r.errors.isEmpty), isTrue);
      expect(data.map((r) => r.draft!.amountMinor), [8432, 250000, 450, 1299]);
      expect(data.map((r) => r.draft!.type), [
        TransactionType.expense,
        TransactionType.income,
        TransactionType.expense,
        TransactionType.income,
      ]);
    });
  });

  group('importContentHash', () {
    test('is deterministic and 16 lowercase hex chars', () {
      final hash = importContentHash(
        date: DateTime(2026, 10),
        amountMinor: 1250,
        accountId: 'acc1',
        payee: 'Store',
        note: 'note',
      );
      expect(hash, hasLength(16));
      expect(RegExp(r'^[0-9a-f]{16}$').hasMatch(hash), isTrue);
      expect(
        importContentHash(
          date: DateTime(2026, 10),
          amountMinor: 1250,
          accountId: 'acc1',
          payee: 'Store',
          note: 'note',
        ),
        hash,
      );
    });

    test('changes when any component changes', () {
      String hash({String? payee, int amount = 1250}) => importContentHash(
        date: DateTime(2026, 10),
        amountMinor: amount,
        accountId: 'acc1',
        payee: payee,
      );
      final base = hash(payee: 'Store');
      expect(hash(payee: 'Other'), isNot(base));
      expect(hash(amount: 1251), isNot(base));
    });
  });

  group('ImportConfig.validate', () {
    test('flags missing required columns', () {
      const config = ImportConfig();
      expect(
        config.validate(3),
        containsAll([
          ImportConfigError.dateColumnRequired,
          ImportConfigError.amountColumnRequired,
        ]),
      );
    });

    test('accepts a valid config', () {
      const config = ImportConfig(dateColumn: 0, amountColumn: 2);
      expect(config.validate(3), isEmpty);
    });

    test('flags out-of-range columns and separator conflicts', () {
      const config = ImportConfig(
        dateColumn: 0,
        amountColumn: 5,
        decimalSeparator: DecimalSeparator.comma,
        thousandsSeparator: ThousandsSeparator.comma,
      );
      expect(
        config.validate(3),
        containsAll([
          ImportConfigError.columnOutOfRange,
          ImportConfigError.separatorConflict,
        ]),
      );
    });

    test('debit/credit mode needs at least one of the columns', () {
      const config = ImportConfig(
        dateColumn: 0,
        signConvention: SignConvention.debitCredit,
      );
      expect(
        config.validate(3),
        contains(ImportConfigError.debitCreditColumnsRequired),
      );
      const ok = ImportConfig(
        dateColumn: 0,
        signConvention: SignConvention.debitCredit,
        debitColumn: 1,
      );
      expect(ok.validate(3), isEmpty);
    });
  });

  group('ImportConfig.suggestForHeaders', () {
    test('guesses the export format', () {
      final config = ImportConfig.suggestForHeaders(const [
        'id',
        'date',
        'type',
        'amount_minor',
        'currency',
        'account',
        'category',
        'payee',
        'note',
      ]);
      expect(config.dateColumn, 1);
      expect(config.amountColumn, 3);
      expect(config.amountMode, AmountColumnMode.minorUnits);
      expect(config.payeeColumn, 7);
      expect(config.noteColumn, 8);
      expect(config.categoryColumn, 6);
      expect(config.accountColumn, 5);
      expect(config.typeColumn, 2);
    });

    test('detects debit/credit headers', () {
      final config = ImportConfig.suggestForHeaders(const [
        'Date',
        'Description',
        'Debit',
        'Credit',
      ]);
      expect(config.signConvention, SignConvention.debitCredit);
      expect(config.debitColumn, 2);
      expect(config.creditColumn, 3);
    });
  });
}
