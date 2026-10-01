import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:drift/drift.dart';
import 'package:meta/meta.dart';

part 'reports_dao.g.dart';

/// Which dimension a report aggregate groups by.
///
/// Every aggregate also groups by currency code, so multi-currency datasets
/// produce one row per (dimension value, currency) — amounts are never
/// converted or mixed.
enum ReportDimension {
  /// Group by transaction category.
  category,

  /// Group by calendar day (local date of [Transactions.occurredAt]).
  day,

  /// Group by account.
  account,

  /// Group by payee text.
  payee,

  /// Group by transaction type.
  type,
}

/// Composite filter for the report aggregates.
///
/// All set filters are ANDed together. An empty [accountIds]/[categoryIds]
/// set means "no restriction"; [types] defaults to income + expense —
/// **transfers are excluded unless explicitly requested**, because a
/// transfer is neither income nor expense (see DECISIONS.md). An empty
/// [types] set matches no rows. Soft-deleted transactions are always
/// excluded.
@immutable
class ReportFilter {
  /// Creates a composite report filter.
  const new({
    this.period,
    this.accountIds = const <String>{},
    this.categoryIds = const <String>{},
    this.types = const <TransactionType>{
      TransactionType.expense,
      TransactionType.income,
    },
    this.payeeContains,
  });

  /// Inclusive date range; null means no date restriction.
  ///
  /// The end day is inclusive here and converted to an exclusive upper
  /// bound internally.
  final DatePeriod? period;

  /// Restrict to these accounts; empty means all accounts.
  final Set<String> accountIds;

  /// Restrict to these categories; empty means all categories.
  final Set<String> categoryIds;

  /// Restrict to these transaction types.
  ///
  /// Defaults to expense + income. Transfers are only aggregated when
  /// explicitly included.
  final Set<TransactionType> types;

  /// Case-insensitive substring match on the payee; null (or empty) means
  /// no payee restriction. `%`, `_` and `\` in the value are escaped, so
  /// they match literally.
  final String? payeeContains;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReportFilter &&
          other.period == period &&
          other.accountIds == accountIds &&
          other.categoryIds == categoryIds &&
          other.types == types &&
          other.payeeContains == payeeContains;

  @override
  int get hashCode =>
      Object.hash(period, accountIds, categoryIds, types, payeeContains);
}

/// The exact SQL text plus bound variables of a report aggregate query.
///
/// Exposed so tests and diagnostics can inspect the statement (e.g. run
/// `EXPLAIN QUERY PLAN` on it); callers should prefer the typed `sumBy*`
/// methods.
@immutable
class ReportQuery {
  /// Creates a report query from its SQL text and bound variables.
  const new({required this.sql, required this.variables});

  /// The SQL statement with positional `?` placeholders.
  final String sql;

  /// Variables bound to the placeholders, in order.
  final List<Variable<Object>> variables;
}

/// Total for one category in one currency.
///
/// [categoryId] and [categoryName] are null for uncategorized transactions;
/// the presentation layer labels those.
@immutable
class CategoryTotal {
  /// Creates a per-category total.
  const new({
    required this.categoryId,
    required this.categoryName,
    required this.currencyCode,
    required this.totalMinor,
    required this.count,
  });

  /// Category id; null for uncategorized transactions.
  final String? categoryId;

  /// Category name; null for uncategorized transactions.
  final String? categoryName;

  /// ISO 4217 currency code of [totalMinor].
  final String currencyCode;

  /// Summed amount in minor units of [currencyCode]; never negative.
  final int totalMinor;

  /// Number of transactions in this group.
  final int count;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CategoryTotal &&
          other.categoryId == categoryId &&
          other.categoryName == categoryName &&
          other.currencyCode == currencyCode &&
          other.totalMinor == totalMinor &&
          other.count == count;

  @override
  int get hashCode =>
      Object.hash(categoryId, categoryName, currencyCode, totalMinor, count);

  @override
  String toString() =>
      'CategoryTotal($categoryName, $currencyCode, $totalMinor, n=$count)';
}

/// Total for one calendar day in one currency.
@immutable
class DayTotal {
  /// Creates a per-day total.
  const new({
    required this.day,
    required this.currencyCode,
    required this.totalMinor,
    required this.count,
  });

  /// The calendar day (local midnight).
  final DateTime day;

  /// ISO 4217 currency code of [totalMinor].
  final String currencyCode;

  /// Summed amount in minor units of [currencyCode]; never negative.
  final int totalMinor;

  /// Number of transactions on this day.
  final int count;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DayTotal &&
          other.day == day &&
          other.currencyCode == currencyCode &&
          other.totalMinor == totalMinor &&
          other.count == count;

  @override
  int get hashCode => Object.hash(day, currencyCode, totalMinor, count);

  @override
  String toString() => 'DayTotal($day, $currencyCode, $totalMinor, n=$count)';
}

/// Total for one account in one currency.
///
/// Each transaction row counts once, under its [Transactions.accountId]
/// (the source leg for transfers).
@immutable
class AccountTotal {
  /// Creates a per-account total.
  const new({
    required this.accountId,
    required this.accountName,
    required this.currencyCode,
    required this.totalMinor,
    required this.count,
  });

  /// Account id.
  final String accountId;

  /// Account name.
  final String accountName;

  /// ISO 4217 currency code of [totalMinor].
  final String currencyCode;

  /// Summed amount in minor units of [currencyCode]; never negative.
  final int totalMinor;

  /// Number of transactions in this group.
  final int count;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AccountTotal &&
          other.accountId == accountId &&
          other.accountName == accountName &&
          other.currencyCode == currencyCode &&
          other.totalMinor == totalMinor &&
          other.count == count;

  @override
  int get hashCode =>
      Object.hash(accountId, accountName, currencyCode, totalMinor, count);

  @override
  String toString() =>
      'AccountTotal($accountName, $currencyCode, $totalMinor, n=$count)';
}

/// Total for one payee in one currency.
@immutable
class PayeeTotal {
  /// Creates a per-payee total.
  const new({
    required this.payee,
    required this.currencyCode,
    required this.totalMinor,
    required this.count,
  });

  /// The payee text, as stored.
  final String payee;

  /// ISO 4217 currency code of [totalMinor].
  final String currencyCode;

  /// Summed amount in minor units of [currencyCode]; never negative.
  final int totalMinor;

  /// Number of transactions for this payee.
  final int count;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PayeeTotal &&
          other.payee == payee &&
          other.currencyCode == currencyCode &&
          other.totalMinor == totalMinor &&
          other.count == count;

  @override
  int get hashCode => Object.hash(payee, currencyCode, totalMinor, count);

  @override
  String toString() =>
      'PayeeTotal($payee, $currencyCode, $totalMinor, n=$count)';
}

/// The single largest transaction matching a [ReportFilter] in one currency.
///
/// Returned by [ReportsDao.largestTransaction]; the reports insights
/// strip's "biggest expense" tile. All fields mirror the underlying
/// transaction row; [categoryId]/[categoryName] are null for
/// uncategorized transactions.
@immutable
class LargestTransaction {
  /// Creates the largest-transaction result.
  const new({
    required this.transactionId,
    required this.amountMinor,
    required this.currencyCode,
    required this.occurredAt,
    this.payee,
    this.note,
    this.categoryId,
    this.categoryName,
  });

  /// The transaction row's id.
  final String transactionId;

  /// Amount in minor units of [currencyCode]; never negative.
  final int amountMinor;

  /// ISO 4217 currency code of [amountMinor].
  final String currencyCode;

  /// When the transaction happened (local midnight, date-only).
  final DateTime occurredAt;

  /// Payee free text; null when unset.
  final String? payee;

  /// Free-form note; null when unset.
  final String? note;

  /// Category id; null for uncategorized transactions.
  final String? categoryId;

  /// Category name; null for uncategorized transactions.
  final String? categoryName;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LargestTransaction &&
          other.transactionId == transactionId &&
          other.amountMinor == amountMinor &&
          other.currencyCode == currencyCode &&
          other.occurredAt == occurredAt &&
          other.payee == payee &&
          other.note == note &&
          other.categoryId == categoryId &&
          other.categoryName == categoryName;

  @override
  int get hashCode => Object.hash(
    transactionId,
    amountMinor,
    currencyCode,
    occurredAt,
    payee,
    note,
    categoryId,
    categoryName,
  );

  @override
  String toString() =>
      'LargestTransaction($transactionId, $currencyCode, $amountMinor, '
      '$payee)';
}

/// Total for one transaction type in one currency.
@immutable
class TypeTotal {
  /// Creates a per-type total.
  const new({
    required this.type,
    required this.currencyCode,
    required this.totalMinor,
    required this.count,
  });

  /// The transaction type of this group.
  final TransactionType type;

  /// ISO 4217 currency code of [totalMinor].
  final String currencyCode;

  /// Summed amount in minor units of [currencyCode]; never negative.
  final int totalMinor;

  /// Number of transactions of this type.
  final int count;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TypeTotal &&
          other.type == type &&
          other.currencyCode == currencyCode &&
          other.totalMinor == totalMinor &&
          other.count == count;

  @override
  int get hashCode => Object.hash(type, currencyCode, totalMinor, count);

  @override
  String toString() =>
      'TypeTotal(${type.name}, $currencyCode, $totalMinor, n=$count)';
}

/// DAO-level report aggregates over [Transactions].
///
/// Every aggregate is computed in SQL (`GROUP BY`), never by grouping rows
/// in memory, and returns typed per-currency result objects — never raw
/// maps. All amounts are integer minor units; currencies are never mixed
/// (each group key includes the currency code).
///
/// Transfers are excluded from income/expense aggregates by default via
/// [ReportFilter.types]; see [ReportFilter] for the exact semantics.
@DriftAccessor(tables: [Transactions, Accounts, Categories])
class ReportsDao extends DatabaseAccessor<AppDatabase> with _$ReportsDaoMixin {
  /// Creates the DAO on the given database.
  new(super.attachedDatabase);

  /// Builds the aggregate SQL for [dimension] under [filter].
  ///
  /// Shared by the typed `sumBy*` methods and exposed for query-plan
  /// verification (`EXPLAIN QUERY PLAN`).
  ReportQuery buildReportQuery(ReportDimension dimension, ReportFilter filter) {
    final select = StringBuffer();
    final groupBy = StringBuffer();
    final orderBy = StringBuffer();
    var join = '';

    switch (dimension) {
      case ReportDimension.category:
        select.write(
          't.category_id AS category_id, c.name AS category_name, '
          't.currency_code AS currency_code, ',
        );
        join = ' LEFT JOIN categories c ON c.id = t.category_id';
        groupBy.write('t.category_id, t.currency_code');
        orderBy.write('total_minor DESC, category_name ASC');
      case ReportDimension.day:
        select.write(
          "date(t.occurred_at, 'unixepoch', 'localtime') AS day, "
          't.currency_code AS currency_code, ',
        );
        groupBy.write('day, t.currency_code');
        orderBy.write('day ASC');
      case ReportDimension.account:
        select.write(
          't.account_id AS account_id, a.name AS account_name, '
          't.currency_code AS currency_code, ',
        );
        join = ' JOIN accounts a ON a.id = t.account_id';
        groupBy.write('t.account_id, t.currency_code');
        orderBy.write('total_minor DESC, account_name ASC');
      case ReportDimension.payee:
        select.write('t.payee AS payee, t.currency_code AS currency_code, ');
        groupBy.write('t.payee, t.currency_code');
        orderBy.write('total_minor DESC, payee ASC');
      case ReportDimension.type:
        select.write('t.type AS type, t.currency_code AS currency_code, ');
        groupBy.write('t.type, t.currency_code');
        orderBy.write('type ASC, currency_code ASC');
    }
    select.write(
      'COALESCE(SUM(t.amount_minor), 0) AS total_minor, '
      'COUNT(*) AS tx_count',
    );

    final where = StringBuffer('t.deleted_at IS NULL');
    final variables = <Variable<Object>>[];
    _appendFilterConditions(where, variables, filter);
    if (dimension == ReportDimension.payee) {
      where.write(' AND t.payee IS NOT NULL');
    }

    final sql =
        'SELECT $select FROM transactions t$join '
        'WHERE $where '
        'GROUP BY $groupBy '
        'ORDER BY $orderBy';
    return ReportQuery(sql: sql, variables: variables);
  }

  /// Appends the shared filter conditions (period, account / category /
  /// type sets, payee substring) to [where], pushing bound variables into
  /// [variables] in order. The soft-delete guard is the caller's own
  /// prefix — every report query starts from `t.deleted_at IS NULL`.
  static void _appendFilterConditions(
    StringBuffer where,
    List<Variable<Object>> variables,
    ReportFilter filter,
  ) {
    void addInClause(String column, Iterable<String> values) {
      final list = values.toList();
      if (list.isEmpty) return;
      where
        ..write(' AND $column IN (')
        ..write(List.filled(list.length, '?').join(', '))
        ..write(')');
      variables.addAll(list.map(Variable.withString));
    }

    final period = filter.period;
    if (period != null) {
      where.write(' AND t.occurred_at >= ? AND t.occurred_at < ?');
      variables
        ..add(Variable.withDateTime(period.start))
        ..add(Variable.withDateTime(dayAfter(period.end)));
    }
    addInClause('t.account_id', filter.accountIds);
    addInClause('t.category_id', filter.categoryIds);
    if (filter.types.isEmpty) {
      where.write(' AND 1 = 0');
    } else {
      addInClause('t.type', filter.types.map((t) => t.name));
    }
    final payee = filter.payeeContains;
    if (payee != null && payee.isNotEmpty) {
      where.write(r" AND t.payee LIKE '%' || ? || '%' ESCAPE '\'");
      variables.add(Variable.withString(_escapeLike(payee)));
    }
  }

  /// Escapes the LIKE wildcards `%` and `_` (and the escape char itself).
  static String _escapeLike(String value) => value
      .replaceAll(r'\', r'\\')
      .replaceAll('%', r'\%')
      .replaceAll('_', r'\_');

  /// Sums [ReportFilter]-matching transactions by category and currency.
  ///
  /// Ordered by total descending. Uncategorized transactions appear as one
  /// row per currency with null [CategoryTotal.categoryId].
  Future<List<CategoryTotal>> sumByCategory(ReportFilter filter) async {
    final query = buildReportQuery(ReportDimension.category, filter);
    final rows = await attachedDatabase
        .customSelect(query.sql, variables: query.variables)
        .get();
    return [
      for (final row in rows)
        CategoryTotal(
          categoryId: row.read<String?>('category_id'),
          categoryName: row.read<String?>('category_name'),
          currencyCode: row.read<String>('currency_code'),
          totalMinor: row.read<int>('total_minor'),
          count: row.read<int>('tx_count'),
        ),
    ];
  }

  /// Sums [ReportFilter]-matching transactions by calendar day and currency.
  ///
  /// Days are local dates derived from [Transactions.occurredAt]; ordered
  /// ascending.
  Future<List<DayTotal>> sumByDay(ReportFilter filter) async {
    final query = buildReportQuery(ReportDimension.day, filter);
    final rows = await attachedDatabase
        .customSelect(query.sql, variables: query.variables)
        .get();
    return [
      for (final row in rows)
        DayTotal(
          // `date()` yields YYYY-MM-DD, which parses as a local midnight.
          day: DateTime.parse(row.read<String>('day')),
          currencyCode: row.read<String>('currency_code'),
          totalMinor: row.read<int>('total_minor'),
          count: row.read<int>('tx_count'),
        ),
    ];
  }

  /// Sums [ReportFilter]-matching transactions by account and currency.
  ///
  /// Each row counts once under its source account ([Transactions.accountId]);
  /// ordered by total descending.
  Future<List<AccountTotal>> sumByAccount(ReportFilter filter) async {
    final query = buildReportQuery(ReportDimension.account, filter);
    final rows = await attachedDatabase
        .customSelect(query.sql, variables: query.variables)
        .get();
    return [
      for (final row in rows)
        AccountTotal(
          accountId: row.read<String>('account_id'),
          accountName: row.read<String>('account_name'),
          currencyCode: row.read<String>('currency_code'),
          totalMinor: row.read<int>('total_minor'),
          count: row.read<int>('tx_count'),
        ),
    ];
  }

  /// Sums [ReportFilter]-matching transactions by payee and currency.
  ///
  /// Transactions without a payee are excluded; ordered by total descending.
  Future<List<PayeeTotal>> sumByPayee(ReportFilter filter) async {
    final query = buildReportQuery(ReportDimension.payee, filter);
    final rows = await attachedDatabase
        .customSelect(query.sql, variables: query.variables)
        .get();
    return [
      for (final row in rows)
        PayeeTotal(
          payee: row.read<String>('payee'),
          currencyCode: row.read<String>('currency_code'),
          totalMinor: row.read<int>('total_minor'),
          count: row.read<int>('tx_count'),
        ),
    ];
  }

  /// Sums [ReportFilter]-matching transactions by type and currency.
  ///
  /// Ordered by type name, then currency code.
  Future<List<TypeTotal>> sumByType(ReportFilter filter) async {
    final query = buildReportQuery(ReportDimension.type, filter);
    final rows = await attachedDatabase
        .customSelect(query.sql, variables: query.variables)
        .get();
    return [
      for (final row in rows)
        TypeTotal(
          type: TransactionType.values.byName(row.read<String>('type')),
          currencyCode: row.read<String>('currency_code'),
          totalMinor: row.read<int>('total_minor'),
          count: row.read<int>('tx_count'),
        ),
    ];
  }

  /// The single largest [ReportFilter]-matching transaction in
  /// [currencyCode], or null when nothing matches.
  ///
  /// Feeds the reports insights strip ("biggest expense"). The currency
  /// is never converted — one row is meaningless across currencies, so
  /// the caller picks one (the strip uses the effective report
  /// currency). Transfers are excluded unless [filter] explicitly
  /// includes them, the same default as every other aggregate. Equal
  /// amounts tie-break toward the earlier [Transactions.occurredAt],
  /// then the row id, so the result is deterministic.
  Future<LargestTransaction?> largestTransaction(
    ReportFilter filter, {
    required String currencyCode,
  }) async {
    final variables = <Variable<Object>>[];
    final where = StringBuffer('t.deleted_at IS NULL');
    _appendFilterConditions(where, variables, filter);
    where.write(' AND t.currency_code = ?');
    variables.add(Variable.withString(currencyCode));
    final rows = await attachedDatabase
        .customSelect(
          'SELECT t.id AS transaction_id, '
          't.amount_minor AS amount_minor, '
          't.currency_code AS currency_code, '
          't.occurred_at AS occurred_at, '
          't.payee AS payee, '
          't.note AS note, '
          't.category_id AS category_id, '
          'c.name AS category_name '
          'FROM transactions t '
          'LEFT JOIN categories c ON c.id = t.category_id '
          'WHERE $where '
          'ORDER BY t.amount_minor DESC, t.occurred_at ASC, t.id ASC '
          'LIMIT 1',
          variables: variables,
        )
        .get();
    if (rows.isEmpty) return null;
    final row = rows.single;
    return LargestTransaction(
      transactionId: row.read<String>('transaction_id'),
      amountMinor: row.read<int>('amount_minor'),
      currencyCode: row.read<String>('currency_code'),
      occurredAt: row.read<DateTime>('occurred_at'),
      payee: row.read<String?>('payee'),
      note: row.read<String?>('note'),
      categoryId: row.read<String?>('category_id'),
      categoryName: row.read<String?>('category_name'),
    );
  }
}
