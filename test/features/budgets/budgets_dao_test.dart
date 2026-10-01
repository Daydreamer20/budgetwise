import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/budgets.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

Future<String> _createBudget(
  AppDatabase db, {
  String? name = 'Groceries',
  BudgetScope scope = BudgetScope.overall,
  int amountMinor = 50000,
}) {
  return db.budgetsDao.createBudget(
    name: name,
    scope: scope,
    amountMinor: amountMinor,
    currencyCode: 'PHP',
    periodType: BudgetPeriodType.monthly,
    anchorStartDate: DateTime(2026, 10),
  );
}

Future<String> _createCategory(AppDatabase db, String name) {
  return db.categoriesDao.createCategory(
    name: name,
    kind: CategoryKind.expense,
  );
}

void main() {
  group('BudgetsDao', () {
    test('insert emits on watchBudgets', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      final expectation = expectLater(
        db.budgetsDao.watchBudgets(),
        emitsThrough(
          predicate<List<Budget>>(
            (budgets) =>
                budgets.length == 1 && budgets.single.name == 'Groceries',
          ),
        ),
      );

      await _createBudget(db);

      await expectation;
    });

    test('archived budgets are hidden unless requested', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      final id = await _createBudget(db);
      await db.budgetsDao.setBudgetArchived(id, archived: true);

      expect(await db.budgetsDao.watchBudgets().first, isEmpty);
      expect(
        await db.budgetsDao.watchBudgets(includeArchived: true).first,
        predicate<List<Budget>>((budgets) => budgets.single.isArchived),
      );
    });

    test('inactive budgets are hidden unless requested', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      final id = await _createBudget(db);
      await db.budgetsDao.setBudgetActive(id, active: false);

      expect(await db.budgetsDao.watchBudgets().first, isEmpty);
      expect(
        await db.budgetsDao.watchBudgets(includeInactive: true).first,
        predicate<List<Budget>>((budgets) => !budgets.single.isActive),
      );
    });

    test('update is reflected in the stream', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      final id = await _createBudget(db);

      final expectation = expectLater(
        db.budgetsDao.watchBudgets(),
        emitsThrough(
          predicate<List<Budget>>(
            (budgets) => budgets.single.amountMinor == 75000,
          ),
        ),
      );

      await db.budgetsDao.updateBudget(
        id,
        const BudgetsCompanion(amountMinor: Value(75000)),
      );

      await expectation;
    });

    test('allocations stream joins categories', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      final budgetId = await _createBudget(db, scope: BudgetScope.group);
      final foodId = await _createCategory(db, 'Food');
      final transportId = await _createCategory(db, 'Transport');
      await db.budgetsDao.addAllocation(
        budgetId: budgetId,
        categoryId: foodId,
        allocatedMinor: 30000,
      );
      await db.budgetsDao.addAllocation(
        budgetId: budgetId,
        categoryId: transportId,
        allocatedMinor: 20000,
      );

      final allocations = await db.budgetsDao
          .watchBudgetAllocations(budgetId)
          .first;

      expect(allocations, hasLength(2));
      // Ordered by category name.
      expect(allocations[0].category.name, 'Food');
      expect(allocations[0].allocation.allocatedMinor, 30000);
      expect(allocations[1].category.name, 'Transport');
      expect(allocations[1].allocation.allocatedMinor, 20000);
    });

    test('same category cannot be allocated twice', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      final budgetId = await _createBudget(db, scope: BudgetScope.category);
      final foodId = await _createCategory(db, 'Food');
      await db.budgetsDao.addAllocation(
        budgetId: budgetId,
        categoryId: foodId,
        allocatedMinor: 30000,
      );

      expect(
        () => db.budgetsDao.addAllocation(
          budgetId: budgetId,
          categoryId: foodId,
          allocatedMinor: 10000,
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('deleteBudget removes allocations atomically', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      final budgetId = await _createBudget(db, scope: BudgetScope.group);
      final foodId = await _createCategory(db, 'Food');
      await db.budgetsDao.addAllocation(
        budgetId: budgetId,
        categoryId: foodId,
        allocatedMinor: 30000,
      );

      await db.budgetsDao.deleteBudget(budgetId);

      expect(await db.budgetsDao.watchBudgetById(budgetId).first, isNull);
      expect(await db.budgetsDao.getAllocations(budgetId), isEmpty);
      // The category itself survives.
      expect(await db.categoriesDao.watchCategoryById(foodId).first, isNotNull);
    });
  });
}
