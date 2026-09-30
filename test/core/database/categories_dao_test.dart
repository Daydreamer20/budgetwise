import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_database.dart';

Future<String> _createCategory(
  AppDatabase db, {
  required String name,
  required CategoryKind kind,
  String? parentId,
  int sortOrder = 0,
}) {
  return db.categoriesDao.createCategory(
    name: name,
    kind: kind,
    parentId: parentId,
    sortOrder: sortOrder,
  );
}

void main() {
  group('CategoriesDao', () {
    test('insert emits on watchCategories', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      final expectation = expectLater(
        db.categoriesDao.watchCategories(),
        // emitsThrough: drift may coalesce the initial empty emission
        // with the insert when they happen back-to-back.
        emitsThrough(
          predicate<List<Category>>(
            (categories) =>
                categories.length == 1 && categories.single.name == 'Groceries',
          ),
        ),
      );

      await _createCategory(db, name: 'Groceries', kind: CategoryKind.expense);

      await expectation;
    });

    test('kind filter separates income and expense', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      await _createCategory(db, name: 'Salary', kind: CategoryKind.income);
      await _createCategory(db, name: 'Groceries', kind: CategoryKind.expense);

      final income = await db.categoriesDao
          .watchCategories(kind: CategoryKind.income)
          .first;
      expect(income.map((c) => c.name), ['Salary']);

      final expense = await db.categoriesDao
          .watchCategories(kind: CategoryKind.expense)
          .first;
      expect(expense.map((c) => c.name), ['Groceries']);
    });

    test('update is reflected in the stream', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      final id = await _createCategory(
        db,
        name: 'Groceries',
        kind: CategoryKind.expense,
      );

      final expectation = expectLater(
        db.categoriesDao.watchCategories(),
        emitsThrough(
          predicate<List<Category>>(
            (categories) => categories.single.name == 'Supermarket',
          ),
        ),
      );

      await db.categoriesDao.updateCategory(
        id,
        const CategoriesCompanion(name: Value('Supermarket')),
      );

      await expectation;
    });

    test('archived categories are hidden unless requested', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      final id = await _createCategory(
        db,
        name: 'Groceries',
        kind: CategoryKind.expense,
      );
      await db.categoriesDao.setCategoryArchived(id, archived: true);

      expect(await db.categoriesDao.watchCategories().first, isEmpty);
      expect(
        (await db.categoriesDao.watchCategories(includeArchived: true).first)
            .single
            .isArchived,
        isTrue,
      );
    });

    test('orders by sortOrder then name', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      await _createCategory(
        db,
        name: 'Dining',
        kind: CategoryKind.expense,
        sortOrder: 2,
      );
      await _createCategory(
        db,
        name: 'Transport',
        kind: CategoryKind.expense,
        sortOrder: 1,
      );
      await _createCategory(
        db,
        name: 'Groceries',
        kind: CategoryKind.expense,
        sortOrder: 1,
      );

      final categories = await db.categoriesDao.watchCategories().first;
      expect(categories.map((c) => c.name), [
        'Groceries',
        'Transport',
        'Dining',
      ]);
    });

    test('sub-categories reference their parent', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      final parentId = await _createCategory(
        db,
        name: 'Food',
        kind: CategoryKind.expense,
      );
      final childId = await _createCategory(
        db,
        name: 'Groceries',
        kind: CategoryKind.expense,
        parentId: parentId,
      );

      final child = await db.categoriesDao.watchCategoryById(childId).first;
      expect(child?.parentId, parentId);
    });

    test('delete removes the category from the stream', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      final id = await _createCategory(
        db,
        name: 'Groceries',
        kind: CategoryKind.expense,
      );

      final expectation = expectLater(
        db.categoriesDao.watchCategories(),
        emitsThrough(isEmpty),
      );

      await db.categoriesDao.deleteCategory(id);

      await expectation;
    });
  });
}
