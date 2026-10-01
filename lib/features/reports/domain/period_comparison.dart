import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/reports/domain/report_periods.dart';
import 'package:meta/meta.dart';

/// Percentage change from [previous] to [current] in basis points
/// (10000 = 100%), computed with exact integer arithmetic — never double.
///
/// Returns 0 when both are zero, and null when [previous] is zero but
/// [current] is not: the change is undefined, and no division by zero
/// occurs. Rounding is half away from zero.
int? percentChangeBasisPoints(int current, int previous) {
  if (previous == 0) {
    return current == 0 ? 0 : null;
  }
  final scaled = (current - previous) * 10000;
  final rounded = (2 * scaled.abs() + previous.abs()) ~/ (2 * previous.abs());
  return scaled >= 0 ? rounded : -rounded;
}

/// One compared figure: the current value vs the comparison window's,
/// with the delta and the percentage change.
@immutable
class ComparisonRow {
  /// Creates the row.
  const new({required this.currentMinor, required this.previousMinor});

  /// Value in the selected window, in minor units.
  final int currentMinor;

  /// Value in the comparison window, in minor units.
  final int previousMinor;

  /// `current − previous`; may be negative.
  int get deltaMinor => currentMinor - previousMinor;

  /// Percentage change in basis points, or null when the previous value
  /// is zero and the current is not (undefined — see
  /// [percentChangeBasisPoints]).
  int? get changeBasisPoints =>
      percentChangeBasisPoints(currentMinor, previousMinor);
}

/// One category's compared spend (expense only).
@immutable
class CategoryComparisonRow {
  /// Creates the row.
  const new({
    required this.categoryId,
    required this.categoryName,
    required this.currentMinor,
    required this.previousMinor,
  });

  /// Category id; null for uncategorized spend.
  final String? categoryId;

  /// Category name; null for uncategorized spend (the UI localizes it).
  final String? categoryName;

  /// Spend in the selected window, in minor units (>= 0).
  final int currentMinor;

  /// Spend in the comparison window, in minor units (>= 0).
  final int previousMinor;

  /// `current − previous`; may be negative.
  int get deltaMinor => currentMinor - previousMinor;

  /// Percentage change in basis points, or null when undefined.
  int? get changeBasisPoints =>
      percentChangeBasisPoints(currentMinor, previousMinor);
}

/// Compared income/expense/net for a window against its comparison
/// window, plus the per-category spend comparison.
///
/// All money stays in integer minor units; percentage changes are basis
/// points (see [percentChangeBasisPoints]).
@immutable
class PeriodComparisonView {
  /// Creates the view.
  const new({
    required this.currencyCode,
    required this.currentPeriod,
    required this.comparisonPeriod,
    required this.mode,
    required this.income,
    required this.expense,
    required this.net,
    required this.categories,
  });

  /// ISO 4217 currency code of every figure.
  final String currencyCode;

  /// The selected window.
  final DatePeriod currentPeriod;

  /// The window it is compared against (previous window or same window
  /// last year, per [mode]).
  final DatePeriod comparisonPeriod;

  /// How [comparisonPeriod] was derived.
  final ReportComparisonMode mode;

  /// Compared income.
  final ComparisonRow income;

  /// Compared expenses.
  final ComparisonRow expense;

  /// Compared net (income − expense).
  final ComparisonRow net;

  /// Per-category spend comparison, current spend descending.
  final List<CategoryComparisonRow> categories;

  /// Whether both windows are empty.
  bool get isEmpty =>
      income.currentMinor == 0 &&
      expense.currentMinor == 0 &&
      income.previousMinor == 0 &&
      expense.previousMinor == 0;
}

/// Maximum category rows in the comparison table.
const int comparisonCategoryRowLimit = 6;

/// Builds the comparison view from DAO aggregates for both windows.
///
/// Keeps only [currencyCode] rows; categories are the union of both
/// windows (so categories that disappeared still show their −100%
/// change), ordered by current spend descending, then previous spend
/// descending, capped at [comparisonCategoryRowLimit].
PeriodComparisonView buildPeriodComparison({
  required String currencyCode,
  required DatePeriod currentPeriod,
  required DatePeriod comparisonPeriod,
  required ReportComparisonMode mode,
  required List<TypeTotal> currentByType,
  required List<TypeTotal> previousByType,
  required List<CategoryTotal> currentByCategory,
  required List<CategoryTotal> previousByCategory,
}) {
  int byType(List<TypeTotal> totals, TransactionType type) => totals
      .where((t) => t.type == type && t.currencyCode == currencyCode)
      .fold<int>(0, (sum, t) => sum + t.totalMinor);

  final income = ComparisonRow(
    currentMinor: byType(currentByType, TransactionType.income),
    previousMinor: byType(previousByType, TransactionType.income),
  );
  final expense = ComparisonRow(
    currentMinor: byType(currentByType, TransactionType.expense),
    previousMinor: byType(previousByType, TransactionType.expense),
  );
  final net = ComparisonRow(
    currentMinor: income.currentMinor - expense.currentMinor,
    previousMinor: income.previousMinor - expense.previousMinor,
  );

  final spend = <String?, _CategorySpend>{};
  void accumulate(List<CategoryTotal> totals, {required bool current}) {
    for (final t in totals) {
      if (t.currencyCode != currencyCode) continue;
      final entry = spend.putIfAbsent(
        t.categoryId,
        () => _CategorySpend(name: t.categoryName),
      );
      if (current) {
        entry.current += t.totalMinor;
      } else {
        entry.previous += t.totalMinor;
      }
    }
  }

  accumulate(currentByCategory, current: true);
  accumulate(previousByCategory, current: false);

  final rows =
      [
        for (final entry in spend.entries)
          CategoryComparisonRow(
            categoryId: entry.key,
            categoryName: entry.value.name,
            currentMinor: entry.value.current,
            previousMinor: entry.value.previous,
          ),
      ]..sort((a, b) {
        final byCurrent = b.currentMinor.compareTo(a.currentMinor);
        return byCurrent != 0
            ? byCurrent
            : b.previousMinor.compareTo(a.previousMinor);
      });
  return PeriodComparisonView(
    currencyCode: currencyCode,
    currentPeriod: currentPeriod,
    comparisonPeriod: comparisonPeriod,
    mode: mode,
    income: income,
    expense: expense,
    net: net,
    categories: rows.length > comparisonCategoryRowLimit
        ? rows.sublist(0, comparisonCategoryRowLimit)
        : rows,
  );
}

class _CategorySpend {
  new({required this.name});

  final String? name;
  int current = 0;
  int previous = 0;
}
