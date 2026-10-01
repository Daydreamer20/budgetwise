import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/features/reports/data/transaction_csv.dart';
import 'package:flutter_test/flutter_test.dart';

Transaction _row({
  required String id,
  required DateTime occurredAt,
  TransactionType type = TransactionType.expense,
  int amountMinor = 1000,
  String currencyCode = 'PHP',
  String accountId = 'acc-cash',
  String? categoryId,
  String? payee,
  String? note,
}) => Transaction(
  id: id,
  type: type,
  amountMinor: amountMinor,
  currencyCode: currencyCode,
  accountId: accountId,
  categoryId: categoryId,
  payee: payee,
  note: note,
  occurredAt: occurredAt,
  createdAt: occurredAt,
  updatedAt: occurredAt,
);

void main() {
  group('buildTransactionCsv', () {
    test('header only when there are no rows', () {
      final csv = buildTransactionCsv(
        rows: const [],
        accountNames: const {},
        categoryNames: const {},
      );
      expect(
        csv,
        'id,date,type,amount_minor,currency,account,category,payee,note\n',
      );
    });

    test('encodes a plain row with ISO date and minor units', () {
      final csv = buildTransactionCsv(
        rows: [
          _row(
            id: 't1',
            occurredAt: DateTime(2026, 9, 5),
            amountMinor: 2500,
            categoryId: 'food',
            payee: 'Corner store',
            note: 'Weekly shop',
          ),
        ],
        accountNames: const {'acc-cash': 'Cash'},
        categoryNames: const {'food': 'Food'},
      );
      final lines = csv.trim().split('\n');
      expect(lines, hasLength(2));
      expect(
        lines[1],
        't1,2026-09-05,expense,2500,PHP,Cash,Food,Corner store,Weekly shop',
      );
    });

    test('sorts ascending by date then id', () {
      final csv = buildTransactionCsv(
        rows: [
          _row(id: 'b', occurredAt: DateTime(2026, 9, 10)),
          _row(id: 'c', occurredAt: DateTime(2026, 9, 5)),
          _row(id: 'a', occurredAt: DateTime(2026, 9, 10)),
        ],
        accountNames: const {},
        categoryNames: const {},
      );
      final ids = csv
          .trim()
          .split('\n')
          .skip(1)
          .map((line) => line.split(',').first)
          .toList();
      expect(ids, ['c', 'a', 'b']);
    });

    test('escapes commas, quotes, and line breaks (RFC 4180)', () {
      final csv = buildTransactionCsv(
        rows: [
          _row(
            id: 't1',
            occurredAt: DateTime(2026, 9, 5),
            payee: 'Say "hi", friend',
            note: 'line one\nline two',
          ),
        ],
        accountNames: const {},
        categoryNames: const {},
      );
      // The note's line break splits the row across two physical lines.
      final lines = csv.split('\n');
      expect(
        lines[0],
        'id,date,type,amount_minor,currency,account,category,payee,note',
      );
      const quotedPayee = '"Say ""hi"", friend"';
      expect(
        lines[1],
        't1,2026-09-05,expense,1000,PHP,acc-cash,,$quotedPayee,"line one',
      );
      expect(lines[2], 'line two"');
      expect(lines[3], isEmpty);
    });

    test('falls back to the row id for unknown accounts', () {
      final csv = buildTransactionCsv(
        rows: [_row(id: 't1', occurredAt: DateTime(2026, 9, 5))],
        accountNames: const {},
        categoryNames: const {},
      );
      expect(csv, contains('t1,2026-09-05,expense,1000,PHP,acc-cash,,,\n'));
    });

    test('empty payee, note, and uncategorized stay empty', () {
      final csv = buildTransactionCsv(
        rows: [
          _row(
            id: 't1',
            occurredAt: DateTime(2026, 9, 5),
            type: TransactionType.income,
          ),
        ],
        accountNames: const {'acc-cash': 'Cash'},
        categoryNames: const {},
      );
      final lines = csv.trim().split('\n');
      expect(lines[1], 't1,2026-09-05,income,1000,PHP,Cash,,,');
    });
  });
}
