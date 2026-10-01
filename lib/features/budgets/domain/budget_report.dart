import 'package:budgetwise/core/database/tables/budgets.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/budgets/domain/budget_progress.dart';
import 'package:meta/meta.dart';

/// Display info for one category, keyed by category id.
///
/// A plain value — no drift rows in domain code — so the report builder
/// stays trivially unit-testable.
typedef CategoryDisplay = ({String name, String? parentId});

/// One row of the budget-vs-actual report: what a category was given
/// versus what it spent in one period.
@immutable
class BudgetReportRow {
  /// Creates the row.
  const new({
    required this.categoryId,
    required this.categoryName,
    required this.budgetedMinor,
    required this.actualMinor,
    required this.percentUsedBasisPoints,
  });

  /// Category this row covers.
  final String categoryId;

  /// Display name of the category (top-level name for overall budgets).
  final String categoryName;

  /// Budgeted amount in minor units: the allocation for scoped budgets,
  /// 0 for overall budgets (which have no allocations).
  final int budgetedMinor;

  /// Actual expense spend in the period, in minor units.
  final int actualMinor;

  /// [budgetedMinor] − [actualMinor]; positive when under budget,
  /// negative when over.
  int get varianceMinor => budgetedMinor - actualMinor;

  /// [actualMinor] as a share of [budgetedMinor] in basis points
  /// (10000 = 100%), rounded half-up; not clamped (overspend reads e.g.
  /// 15000). With no budget line (`budgetedMinor == 0`) any spend reads
  /// as fully used (10000), zero spend as 0 — the same convention as
  /// [BudgetProgressCalculator].
  final int percentUsedBasisPoints;

  @override
  String toString() =>
      'BudgetReportRow($categoryName: actual=$actualMinor of '
      '$budgetedMinor, $percentUsedBasisPoints bps)';
}

/// The budget-vs-actual report for one period: one row per category plus
/// totals.
@immutable
class BudgetReport {
  /// Creates the report.
  const new({
    required this.period,
    required this.rows,
    required this.totalBudgetedMinor,
    required this.totalActualMinor,
    required this.totalPercentUsedBasisPoints,
  });

  /// The period this report covers.
  final DatePeriod period;

  /// Per-category rows, sorted by category name.
  final List<BudgetReportRow> rows;

  /// Sum of the rows' [BudgetReportRow.budgetedMinor].
  final int totalBudgetedMinor;

  /// Sum of the rows' [BudgetReportRow.actualMinor].
  final int totalActualMinor;

  /// Total actual as a share of total budgeted in basis points, same
  /// zero-budget convention as the rows.
  final int totalPercentUsedBasisPoints;

  /// [totalBudgetedMinor] − [totalActualMinor].
  int get totalVarianceMinor => totalBudgetedMinor - totalActualMinor;
}

/// Builds the per-category rows of a budget-vs-actual report for one
/// [period].
///
/// Pure: no I/O, no `DateTime.now()`. All money stays in integer minor
/// units; percentages are integer basis points — never `double`.
///
/// - [scope]: for [BudgetScope.category]/[BudgetScope.group] every
///   allocated category gets a row (0 actual where there is no spend);
///   spend on non-allocated categories is dropped (exact id match, no
///   parent/child rollup — same rule as the progress aggregation).
/// - For [BudgetScope.overall] rows are the top-level categories with
///   spend in the period: each transaction's category is walked up via
///   [categoriesById] parent links and its spend attributed to the
///   top-level ancestor. Categories missing from [categoriesById] count
///   as their own top level (named by id). Transactions without a
///   category cannot be attributed and are not in [spentMinorByCategoryId].
/// - [allocatedMinorByCategoryId] holds the allocation per category id
///   (empty for overall budgets); [spentMinorByCategoryId] holds expense
///   spend in [period] keyed by the transaction's own category id,
///   already filtered to the budget's currency (the caller owns the
///   period/currency filtering — see `budget_report_providers.dart`).
/// - Rows sort by category name; a category missing from
///   [categoriesById] falls back to its id as the name.
BudgetReport buildBudgetReport({
  required DatePeriod period,
  required BudgetScope scope,
  required Map<String, int> allocatedMinorByCategoryId,
  required Map<String, CategoryDisplay> categoriesById,
  required Map<String, int> spentMinorByCategoryId,
}) {
  final rows = <BudgetReportRow>[];
  if (scope == BudgetScope.overall) {
    // Roll each transaction's category up to its top-level ancestor.
    final spentByTopLevel = <String, int>{};
    for (final entry in spentMinorByCategoryId.entries) {
      if (entry.value <= 0) continue;
      final topLevelId = _topLevelId(entry.key, categoriesById);
      spentByTopLevel.update(
        topLevelId,
        (sum) => sum + entry.value,
        ifAbsent: () => entry.value,
      );
    }
    for (final entry in spentByTopLevel.entries) {
      rows.add(
        BudgetReportRow(
          categoryId: entry.key,
          categoryName: categoriesById[entry.key]?.name ?? entry.key,
          budgetedMinor: 0,
          actualMinor: entry.value,
          percentUsedBasisPoints: _percentBasisPoints(
            part: entry.value,
            whole: 0,
          ),
        ),
      );
    }
  } else {
    for (final entry in allocatedMinorByCategoryId.entries) {
      if (entry.value < 0) {
        throw ArgumentError.value(
          entry.value,
          'allocatedMinorByCategoryId[${entry.key}]',
          'must be >= 0',
        );
      }
      final spent = spentMinorByCategoryId[entry.key] ?? 0;
      if (spent < 0) {
        throw ArgumentError.value(
          spent,
          'spentMinorByCategoryId[${entry.key}]',
          'must be >= 0',
        );
      }
      rows.add(
        BudgetReportRow(
          categoryId: entry.key,
          categoryName: categoriesById[entry.key]?.name ?? entry.key,
          budgetedMinor: entry.value,
          actualMinor: spent,
          percentUsedBasisPoints: _percentBasisPoints(
            part: spent,
            whole: entry.value,
          ),
        ),
      );
    }
  }
  rows.sort((a, b) => a.categoryName.compareTo(b.categoryName));
  var totalBudgeted = 0;
  var totalActual = 0;
  for (final row in rows) {
    totalBudgeted += row.budgetedMinor;
    totalActual += row.actualMinor;
  }
  return BudgetReport(
    period: period,
    rows: rows,
    totalBudgetedMinor: totalBudgeted,
    totalActualMinor: totalActual,
    totalPercentUsedBasisPoints: _percentBasisPoints(
      part: totalActual,
      whole: totalBudgeted,
    ),
  );
}

/// Walks [categoryId] up the parent chain to its top-level ancestor.
///
/// Unknown ids and parent cycles resolve to the id itself, so a row is
/// always attributable.
String _topLevelId(
  String categoryId,
  Map<String, CategoryDisplay> categoriesById,
) {
  var current = categoryId;
  final seen = <String>{categoryId};
  while (true) {
    final parent = categoriesById[current]?.parentId;
    if (parent == null || !seen.add(parent)) return current;
    current = parent;
  }
}

/// `part ÷ whole` in basis points (10000 = 100%), rounded half-up.
///
/// Not clamped: overspend reads above 10000. When `whole <= 0` the ratio
/// is undefined — any positive spend reads as fully used (10000), zero
/// spend as 0. Same convention as the progress calculator.
int _percentBasisPoints({required int part, required int whole}) {
  if (whole > 0) {
    return _halfUpDivide(
      BigInt.from(part) * BigInt.from(10000),
      BigInt.from(whole),
    );
  }
  return part > 0 ? 10000 : 0;
}

/// `numerator ÷ denominator`, rounded half-up, as an int.
///
/// [denominator] must be positive and [numerator] non-negative. Same
/// integer-only convention as the progress calculator.
int _halfUpDivide(BigInt numerator, BigInt denominator) {
  return ((numerator * BigInt.two + denominator) ~/ (denominator * BigInt.two))
      .toInt();
}
