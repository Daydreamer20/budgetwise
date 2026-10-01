import 'dart:convert';
import 'dart:io';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/accounts/domain/account_balance.dart';
import 'package:budgetwise/features/import_export/data/export_providers.dart';
import 'package:budgetwise/features/import_export/data/statement_pdf.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../../core/database/test_database.dart';

/// The export filter window used by this test: September 2026.
final _filterPeriod = DatePeriod(
  start: DateTime(2026, 9),
  end: DateTime(2026, 9, 30),
);

/// Seeds one USD account with a pre-period income, an in-period expense
/// and an in-period transfer out (with fee). Returns the account id.
Future<String> _seedStatementDb(AppDatabase db) async {
  final checkingId = await db.accountsDao.createAccount(
    name: 'Checking',
    type: AccountType.cash,
    currencyCode: 'USD',
    openingBalanceMinor: 100000,
    openingDate: DateTime(2026),
  );
  final cashId = await db.accountsDao.createAccount(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'USD',
  );
  await db.transactionsDao.createTransaction(
    type: TransactionType.income,
    amountMinor: 50000,
    currencyCode: 'USD',
    accountId: checkingId,
    occurredAt: DateTime(2026, 8, 20),
    payee: 'Old employer',
  );
  await db.transactionsDao.createTransaction(
    type: TransactionType.expense,
    amountMinor: 2500,
    currencyCode: 'USD',
    accountId: checkingId,
    occurredAt: DateTime(2026, 9, 5),
    payee: 'Grocery',
  );
  await db.transactionsDao.createTransaction(
    type: TransactionType.transfer,
    amountMinor: 40000,
    currencyCode: 'USD',
    accountId: checkingId,
    toAccountId: cashId,
    transferFeeMinor: 100,
    occurredAt: DateTime(2026, 9, 10),
    note: 'ATM',
  );
  return checkingId;
}

ProviderContainer _container(AppDatabase db) => ProviderContainer(
  overrides: [
    appDatabaseProvider.overrideWithValue(db),
    currentTransactionFilterProvider.overrideWithValue(
      ReportFilter(period: _filterPeriod),
    ),
  ],
);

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

void main() {
  setUpAll(() => initializeDateFormatting('en'));

  group('accountStatementProvider', () {
    test('assembles opening, lines and closing from the database', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final checkingId = await _seedStatementDb(db);
      final container = _container(db);
      addTearDown(container.dispose);

      final data = await container.read(
        accountStatementProvider(checkingId).future,
      );

      expect(data.accountName, 'Checking');
      expect(data.currencyCode, 'USD');
      // Pre-period income folds into the opening balance.
      expect(data.openingBalanceMinor, 150000);
      expect(data.lines, hasLength(2));
      expect(data.lines[0].type, TransactionType.expense);
      expect(data.lines[0].amountMinor, -2500);
      expect(data.lines[0].balanceMinor, 147500);
      expect(data.lines[1].type, TransactionType.transfer);
      expect(data.lines[1].amountMinor, -40100);
      expect(data.lines[1].balanceMinor, 107400);
      expect(data.closingBalanceMinor, 107400);
    });

    test('closing converges to the live account balance', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final checkingId = await _seedStatementDb(db);
      final container = _container(db);
      addTearDown(container.dispose);

      final data = await container.read(
        accountStatementProvider(checkingId).future,
      );
      final account = await db.accountsDao.getAccount(checkingId);
      final rows = await db.transactionsDao.getTransactions();
      final live = AccountBalance.of(account!, rows).minorUnits;

      // The same rows the balance use case sees — the PDF's closing
      // balance matches the on-screen account balance.
      expect(data.closingBalanceMinor, live);
    });

    test('throws StateError for an unknown account', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      await _seedStatementDb(db);
      final container = _container(db);
      addTearDown(container.dispose);

      await expectLater(
        container.read(accountStatementProvider('nope').future),
        throwsStateError,
      );
    });

    test('throws StateError when the filter has no period', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final checkingId = await _seedStatementDb(db);
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          currentTransactionFilterProvider.overrideWithValue(
            const ReportFilter(),
          ),
        ],
      );
      addTearDown(container.dispose);

      await expectLater(
        container.read(accountStatementProvider(checkingId).future),
        throwsStateError,
      );
    });
  });

  group('statement PDF vs provider data', () {
    test('PDF figures agree with the provider-assembled data', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final checkingId = await _seedStatementDb(db);
      final container = _container(db);
      addTearDown(container.dispose);

      final data = await container.read(
        accountStatementProvider(checkingId).future,
      );
      final bytes = await buildStatementPdf(
        data: data,
        strings: _strings(),
        periodLabel: 'Sep 2026',
        locale: 'en',
        typeLabel: (type) => type.name,
      ).save();

      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      // The PDF is built from the exact provider data, so its figures
      // match the view model by construction; the decompressed text
      // carries the running balances.
      final text = _statementPdfText(bytes);
      expect(text, contains(r'$1,475.00'));
      expect(text, contains(r'$1,074.00'));
      expect(text, contains(r'$1,500.00'));
    });
  });
}

/// Decompresses FlateDecode page streams the same way the report PDF
/// test does, so figure assertions run on the raw text.
String _statementPdfText(List<int> bytes) {
  final out = StringBuffer();
  final markers = ['stream\r\n'.codeUnits, 'stream\n'.codeUnits];
  for (final marker in markers) {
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
        // Not a deflated stream; skip.
      }
      i = end;
    }
  }
  return out.toString();
}

int _indexOf(List<int> haystack, List<int> needle, int from) {
  outer:
  for (var i = from; i + needle.length <= haystack.length; i++) {
    for (var j = 0; j < needle.length; j++) {
      if (haystack[i + j] != needle[j]) continue outer;
    }
    return i;
  }
  return -1;
}
