import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/reports/domain/report_filter_match.dart';
import 'package:flutter_test/flutter_test.dart';

final _period = DatePeriod(
  start: DateTime(2026, 9),
  end: DateTime(2026, 9, 30),
);

int _nextId = 0;

Transaction _transaction({
  required TransactionType type,
  String accountId = 'acc-1',
  String? toAccountId,
  String? categoryId,
  String? payee,
  DateTime? occurredAt,
  DateTime? deletedAt,
}) {
  _nextId += 1;
  final at = occurredAt ?? DateTime(2026, 9, 15);
  return Transaction(
    id: 'tx-$_nextId',
    type: type,
    amountMinor: 100,
    currencyCode: 'PHP',
    accountId: accountId,
    toAccountId: toAccountId,
    occurredAt: at,
    categoryId: categoryId,
    payee: payee,
    deletedAt: deletedAt,
    createdAt: at,
    updatedAt: at,
  );
}

ReportFilter _filter({
  DatePeriod? period,
  Set<String>? accountIds,
  Set<String>? categoryIds,
  Set<TransactionType>? types,
  String? payeeContains,
}) => ReportFilter(
  period: period ?? _period,
  accountIds: accountIds ?? const {},
  categoryIds: categoryIds ?? const {},
  types: types ?? const {TransactionType.expense, TransactionType.income},
  payeeContains: payeeContains,
);

void main() {
  group('matchesReportFilter', () {
    test('matches a plain in-window transaction', () {
      expect(
        matchesReportFilter(
          _transaction(type: TransactionType.expense),
          _filter(),
        ),
        isTrue,
      );
    });

    test('type restriction excludes income', () {
      expect(
        matchesReportFilter(
          _transaction(type: TransactionType.income),
          _filter(types: {TransactionType.expense}),
        ),
        isFalse,
      );
    });

    test('empty type set matches nothing', () {
      expect(
        matchesReportFilter(
          _transaction(type: TransactionType.expense),
          _filter(types: const {}),
        ),
        isFalse,
      );
    });

    test('period bounds are inclusive', () {
      final filter = _filter();
      expect(
        matchesReportFilter(
          _transaction(
            type: TransactionType.expense,
            occurredAt: DateTime(2026, 9),
          ),
          filter,
        ),
        isTrue,
      );
      expect(
        matchesReportFilter(
          _transaction(
            type: TransactionType.expense,
            occurredAt: DateTime(2026, 9, 30),
          ),
          filter,
        ),
        isTrue,
      );
      expect(
        matchesReportFilter(
          _transaction(
            type: TransactionType.expense,
            occurredAt: DateTime(2026, 10),
          ),
          filter,
        ),
        isFalse,
      );
      expect(
        matchesReportFilter(
          _transaction(
            type: TransactionType.expense,
            occurredAt: DateTime(2026, 8, 31),
          ),
          filter,
        ),
        isFalse,
      );
    });

    test('account restriction matches the source account', () {
      expect(
        matchesReportFilter(
          _transaction(type: TransactionType.expense, accountId: 'acc-2'),
          _filter(accountIds: {'acc-1'}),
        ),
        isFalse,
      );
      expect(
        matchesReportFilter(
          _transaction(type: TransactionType.expense),
          _filter(accountIds: {'acc-1'}),
        ),
        isTrue,
      );
    });

    test('transfer matches on its source account only', () {
      final transfer = _transaction(
        type: TransactionType.transfer,
        toAccountId: 'acc-2',
      );
      expect(
        matchesReportFilter(
          transfer,
          _filter(accountIds: {'acc-1'}, types: {TransactionType.transfer}),
        ),
        isTrue,
      );
      // The destination account alone does not match the transfer.
      expect(
        matchesReportFilter(
          transfer,
          _filter(accountIds: {'acc-2'}, types: {TransactionType.transfer}),
        ),
        isFalse,
      );
    });

    test('category restriction matches the category id', () {
      expect(
        matchesReportFilter(
          _transaction(type: TransactionType.expense, categoryId: 'cat-1'),
          _filter(categoryIds: {'cat-2'}),
        ),
        isFalse,
      );
      expect(
        matchesReportFilter(
          _transaction(type: TransactionType.expense, categoryId: 'cat-1'),
          _filter(categoryIds: {'cat-1'}),
        ),
        isTrue,
      );
    });

    test('uncategorized rows never match a non-empty category set', () {
      expect(
        matchesReportFilter(
          _transaction(type: TransactionType.expense),
          _filter(categoryIds: {'cat-1'}),
        ),
        isFalse,
      );
    });

    test('payee search is case-insensitive substring', () {
      const filter = 'COFFEE';
      expect(
        matchesReportFilter(
          _transaction(type: TransactionType.expense, payee: 'Coffee Shop'),
          _filter(payeeContains: filter),
        ),
        isTrue,
      );
      expect(
        matchesReportFilter(
          _transaction(type: TransactionType.expense, payee: 'Bookstore'),
          _filter(payeeContains: filter),
        ),
        isFalse,
      );
    });

    test('rows without a payee never match a payee search', () {
      expect(
        matchesReportFilter(
          _transaction(type: TransactionType.expense),
          _filter(payeeContains: 'coffee'),
        ),
        isFalse,
      );
    });

    test('soft-deleted rows never match', () {
      expect(
        matchesReportFilter(
          _transaction(
            type: TransactionType.expense,
            deletedAt: DateTime(2026, 9, 16),
          ),
          _filter(),
        ),
        isFalse,
      );
    });

    test('transfer is excluded by the default income/expense type set', () {
      expect(
        matchesReportFilter(
          _transaction(type: TransactionType.transfer, toAccountId: 'acc-2'),
          _filter(),
        ),
        isFalse,
      );
    });
  });
}
