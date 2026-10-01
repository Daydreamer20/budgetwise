import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:drift/drift.dart';

/// The recurrence of a budget period.
///
/// One-time budgets (a trip, an event) are represented as [custom] with an
/// explicit [Budgets.anchorStartDate]/[Budgets.customEndDate] range.
enum BudgetPeriodType {
  /// A calendar month, honoring the budget's [Budgets.monthStartDay]
  /// (or the global month-start-day setting when null).
  monthly,

  /// A 7-day window anchored on [Budgets.anchorStartDate].
  weekly,

  /// An explicit date range, also used for one-time budgets.
  custom,
}

/// What a budget covers.
///
/// - [overall]: the whole budget amount; no category links.
/// - [category]: a single category; exactly one link row.
/// - [group]: several categories with per-category allocations.
enum BudgetScope {
  /// Whole-budget total, no category links.
  overall,

  /// Exactly one category.
  category,

  /// Several categories with per-category allocations.
  group,
}

/// Budgets: named spending limits over a [BudgetPeriodType] period.
///
/// Amounts are integer minor units of [currencyCode]; never `double`.
/// Period semantics are defined by `budgetPeriod()` in
/// `features/budgets/domain/budget_periods.dart`:
/// - [BudgetPeriodType.monthly]: the month containing [anchorStartDate],
///   with months starting on [monthStartDay] (1–31) when set, else the
///   global month-start-day setting.
/// - [BudgetPeriodType.weekly]: the 7-day window starting on
///   [anchorStartDate] (date-only).
/// - [BudgetPeriodType.custom]: [anchorStartDate]..[customEndDate]
///   inclusive; used for one-time budgets with explicit ranges.
class Budgets extends Table {
  /// UUID v4 primary key.
  TextColumn get id => text()();

  /// Display name; null means "unnamed budget".
  TextColumn get name => text().nullable()();

  /// What the budget covers, stored as the enum name.
  TextColumn get scope => textEnum<BudgetScope>()();

  /// Total budget amount in minor units of [currencyCode]; positive.
  IntColumn get amountMinor => integer()();

  /// ISO 4217 currency code of [amountMinor].
  TextColumn get currencyCode => text()();

  /// Monthly, weekly, or custom — stored as the enum name.
  TextColumn get periodType => textEnum<BudgetPeriodType>()();

  /// Anchor date for the period: the month/week containing it, or the
  /// custom range's start (user-facing date, time-of-day ignored).
  DateTimeColumn get anchorStartDate => dateTime()();

  /// End of a custom range (inclusive); null for monthly/weekly budgets.
  DateTimeColumn get customEndDate => dateTime().nullable()();

  /// Month-start day (1–31) overriding the global setting for monthly
  /// budgets; null means "use the global setting".
  IntColumn get monthStartDay => integer().nullable()();

  /// Whether leftover/overspend rolls into the next period (interpreted
  /// by the Phase 2 progress calculator).
  BoolColumn get rolloverEnabled =>
      boolean().withDefault(const Constant(false))();

  /// Alert thresholds as a JSON array of decimal strings in (0, 1],
  /// e.g. `["0.5","0.8","1.0"]`; null means "use the defaults".
  TextColumn get alertThresholdsJson => text().nullable()();

  /// Inactive budgets are kept for history but excluded from the active
  /// list.
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();

  /// Archived budgets are hidden from the active list but keep their
  /// history (same convention as accounts and categories).
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();

  /// Row creation timestamp.
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  /// Row last-update timestamp (maintained by the DAOs).
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Per-category allocations of a budget ([BudgetScope.category] or
/// [BudgetScope.group]).
///
/// A budget may not link the same category twice.
class BudgetCategories extends Table {
  /// UUID v4 primary key.
  TextColumn get id => text()();

  /// Budget this allocation belongs to.
  TextColumn get budgetId => text().references(Budgets, #id)();

  /// Allocated category.
  TextColumn get categoryId => text().references(Categories, #id)();

  /// Allocated amount in minor units of the budget's currency; positive.
  IntColumn get allocatedMinor => integer()();

  /// Row creation timestamp.
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  /// Row last-update timestamp (maintained by the DAOs).
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<Set<Column>> get uniqueKeys => [
    {budgetId, categoryId},
  ];
}
