import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/budgets.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

part 'budgets_dao.g.dart';

/// Data access for [Budgets] and [BudgetCategories]: reactive streams
/// plus CRUD.
///
/// Budget rows are written through the budget service, which validates the
/// draft (scope/category-count rules, period fields) before calling here;
/// the DAO itself does no domain validation.
@DriftAccessor(tables: [Budgets, BudgetCategories, Categories])
class BudgetsDao extends DatabaseAccessor<AppDatabase> with _$BudgetsDaoMixin {
  /// Creates the DAO on the given database.
  new(super.attachedDatabase);

  /// Watches budgets ordered by name, then creation time.
  ///
  /// Archived budgets are excluded unless [includeArchived] is true;
  /// inactive budgets are excluded unless [includeInactive] is true.
  Stream<List<Budget>> watchBudgets({
    bool includeArchived = false,
    bool includeInactive = false,
  }) {
    final query = select(budgets)
      ..orderBy([
        (b) => OrderingTerm.asc(b.name),
        (b) => OrderingTerm.asc(b.createdAt),
      ])
      ..where((b) {
        Expression<bool> filter = const Constant(true);
        if (!includeArchived) {
          filter = filter & b.isArchived.equals(false);
        }
        if (!includeInactive) {
          filter = filter & b.isActive.equals(true);
        }
        return filter;
      });
    return query.watch();
  }

  /// One-shot fetch of budgets ordered by name, then creation time.
  ///
  /// Same filters as [watchBudgets]; used by the service for the
  /// next-period duplicate check.
  Future<List<Budget>> getBudgets({
    bool includeArchived = false,
    bool includeInactive = false,
  }) {
    final query = select(budgets)
      ..orderBy([
        (b) => OrderingTerm.asc(b.name),
        (b) => OrderingTerm.asc(b.createdAt),
      ])
      ..where((b) {
        Expression<bool> filter = const Constant(true);
        if (!includeArchived) {
          filter = filter & b.isArchived.equals(false);
        }
        if (!includeInactive) {
          filter = filter & b.isActive.equals(true);
        }
        return filter;
      });
    return query.get();
  }

  /// Watches a single budget by [id]; emits null when it does not exist.
  Stream<Budget?> watchBudgetById(String id) {
    return (select(budgets)..where((b) => b.id.equals(id))).watchSingleOrNull();
  }

  /// One-shot fetch of the budget with [id]; null when it does not exist.
  Future<Budget?> getBudget(String id) {
    return (select(budgets)..where((b) => b.id.equals(id))).getSingleOrNull();
  }

  /// Watches the allocations of [budgetId] joined with their categories,
  /// ordered by category name.
  Stream<List<({BudgetCategory allocation, Category category})>>
  watchBudgetAllocations(String budgetId) {
    final query =
        select(budgetCategories).join([
            innerJoin(
              categories,
              categories.id.equalsExp(budgetCategories.categoryId),
            ),
          ])
          ..where(budgetCategories.budgetId.equals(budgetId))
          ..orderBy([OrderingTerm.asc(categories.name)]);
    return query.watch().map(
      (rows) => rows
          .map(
            (row) => (
              allocation: row.readTable(budgetCategories),
              category: row.readTable(categories),
            ),
          )
          .toList(),
    );
  }

  /// One-shot fetch of the allocations of [budgetId].
  Future<List<BudgetCategory>> getAllocations(String budgetId) {
    return (select(
      budgetCategories,
    )..where((bc) => bc.budgetId.equals(budgetId))).get();
  }

  /// Inserts a budget row and returns its generated UUID.
  ///
  /// Callers must validate the draft first (the budget service does).
  Future<String> createBudget({
    required BudgetScope scope,
    required int amountMinor,
    required String currencyCode,
    required BudgetPeriodType periodType,
    required DateTime anchorStartDate,
    String? name,
    DateTime? customEndDate,
    int? monthStartDay,
    bool rolloverEnabled = false,
    String? alertThresholdsJson,
    bool isActive = true,
  }) async {
    final id = const Uuid().v4();
    await into(budgets).insert(
      BudgetsCompanion.insert(
        id: id,
        name: Value(name),
        scope: scope,
        amountMinor: amountMinor,
        currencyCode: currencyCode,
        periodType: periodType,
        anchorStartDate: anchorStartDate,
        customEndDate: Value(customEndDate),
        monthStartDay: Value(monthStartDay),
        rolloverEnabled: Value(rolloverEnabled),
        alertThresholdsJson: Value(alertThresholdsJson),
        isActive: Value(isActive),
      ),
    );
    return id;
  }

  /// Updates the budget with [id]; [companion] holds the changed fields.
  ///
  /// [Budgets.updatedAt] is always refreshed to now.
  Future<void> updateBudget(String id, BudgetsCompanion companion) async {
    await (update(budgets)..where((b) => b.id.equals(id))).write(
      companion.copyWith(updatedAt: Value(DateTime.now())),
    );
  }

  /// Archives or unarchives the budget with [id].
  Future<void> setBudgetArchived(String id, {required bool archived}) async {
    await (update(budgets)..where((b) => b.id.equals(id))).write(
      BudgetsCompanion(
        isArchived: Value(archived),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Activates or deactivates the budget with [id].
  Future<void> setBudgetActive(String id, {required bool active}) async {
    await (update(budgets)..where((b) => b.id.equals(id))).write(
      BudgetsCompanion(
        isActive: Value(active),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Hard-deletes the budget with [id] and its allocations atomically.
  Future<void> deleteBudget(String id) async {
    await transaction(() async {
      await (delete(
        budgetCategories,
      )..where((bc) => bc.budgetId.equals(id))).go();
      await (delete(budgets)..where((b) => b.id.equals(id))).go();
    });
  }

  /// Inserts an allocation and returns its generated UUID.
  Future<String> addAllocation({
    required String budgetId,
    required String categoryId,
    required int allocatedMinor,
  }) async {
    final id = const Uuid().v4();
    await into(budgetCategories).insert(
      BudgetCategoriesCompanion.insert(
        id: id,
        budgetId: budgetId,
        categoryId: categoryId,
        allocatedMinor: allocatedMinor,
      ),
    );
    return id;
  }

  /// Updates the allocation with [id]; [companion] holds the changed
  /// fields. [BudgetCategories.updatedAt] is always refreshed to now.
  Future<void> updateAllocation(
    String id,
    BudgetCategoriesCompanion companion,
  ) async {
    await (update(budgetCategories)..where((bc) => bc.id.equals(id))).write(
      companion.copyWith(updatedAt: Value(DateTime.now())),
    );
  }

  /// Hard-deletes the allocation with [id].
  Future<void> removeAllocation(String id) async {
    await (delete(budgetCategories)..where((bc) => bc.id.equals(id))).go();
  }
}
