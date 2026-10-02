// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'category_learning_dao.dart';

// ignore_for_file: type=lint
mixin _$CategoryLearningDaoMixin on DatabaseAccessor<AppDatabase> {
  $CategoriesTable get categories => attachedDatabase.categories;
  $CategoryLearningTable get categoryLearning =>
      attachedDatabase.categoryLearning;
  CategoryLearningDaoManager get managers => CategoryLearningDaoManager(this);
}

class CategoryLearningDaoManager {
  final _$CategoryLearningDaoMixin _db;
  CategoryLearningDaoManager(this._db);
  $$CategoriesTableTableManager get categories =>
      $$CategoriesTableTableManager(_db.attachedDatabase, _db.categories);
  $$CategoryLearningTableTableManager get categoryLearning =>
      $$CategoryLearningTableTableManager(
        _db.attachedDatabase,
        _db.categoryLearning,
      );
}
