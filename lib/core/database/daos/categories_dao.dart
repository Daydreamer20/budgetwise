import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

part 'categories_dao.g.dart';

/// Data access for [Categories]: reactive streams plus CRUD.
///
/// Two-level nesting is enforced by callers, not here.
@DriftAccessor(tables: [Categories])
class CategoriesDao extends DatabaseAccessor<AppDatabase>
    with _$CategoriesDaoMixin {
  /// Creates the DAO on the given database.
  new(super.attachedDatabase);

  /// Watches categories ordered by [Categories.sortOrder], then name.
  ///
  /// Filters by [kind] when given; archived categories are excluded
  /// unless [includeArchived] is true.
  Stream<List<Category>> watchCategories({
    CategoryKind? kind,
    bool includeArchived = false,
  }) {
    final query = select(categories)
      ..orderBy([
        (c) => OrderingTerm.asc(c.sortOrder),
        (c) => OrderingTerm.asc(c.name),
      ])
      ..where((c) {
        Expression<bool> filter = const Constant(true);
        if (kind != null) {
          filter = filter & c.kind.equalsValue(kind);
        }
        if (!includeArchived) {
          filter = filter & c.isArchived.equals(false);
        }
        return filter;
      });
    return query.watch();
  }

  /// Watches a single category by [id]; emits null when it does not exist.
  Stream<Category?> watchCategoryById(String id) {
    return (select(
      categories,
    )..where((c) => c.id.equals(id))).watchSingleOrNull();
  }

  /// Inserts a category and returns its generated UUID.
  Future<String> createCategory({
    required String name,
    required CategoryKind kind,
    String? parentId,
    String? icon,
    String? color,
    int sortOrder = 0,
  }) async {
    final id = const Uuid().v4();
    await into(categories).insert(
      CategoriesCompanion.insert(
        id: id,
        name: name,
        kind: kind,
        parentId: Value(parentId),
        icon: Value(icon),
        color: Value(color),
        sortOrder: Value(sortOrder),
      ),
    );
    return id;
  }

  /// One-shot fetch of the category with [id]; null when it does not exist.
  Future<Category?> getCategory(String id) {
    return (select(
      categories,
    )..where((c) => c.id.equals(id))).getSingleOrNull();
  }

  /// One-shot fetch of all categories ordered by [Categories.sortOrder],
  /// then name.
  ///
  /// Filters by [kind] when given; archived categories are excluded
  /// unless [includeArchived] is true.
  Future<List<Category>> getCategories({
    CategoryKind? kind,
    bool includeArchived = false,
  }) {
    final query =
        select(categories)
          ..orderBy([
            (c) => OrderingTerm.asc(c.sortOrder),
            (c) => OrderingTerm.asc(c.name),
          ])
          ..where((c) {
            Expression<bool> filter = const Constant(true);
            if (kind != null) {
              filter = filter & c.kind.equalsValue(kind);
            }
            if (!includeArchived) {
              filter = filter & c.isArchived.equals(false);
            }
            return filter;
          });
    return query.get();
  }

  /// Updates the category with [id]; [companion] holds the changed fields.
  ///
  /// [Categories.updatedAt] is always refreshed to now.
  Future<void> updateCategory(String id, CategoriesCompanion companion) async {
    await (update(categories)..where((c) => c.id.equals(id))).write(
      companion.copyWith(updatedAt: Value(DateTime.now())),
    );
  }

  /// Archives or unarchives the category with [id].
  Future<void> setCategoryArchived(String id, {required bool archived}) async {
    await (update(categories)..where((c) => c.id.equals(id))).write(
      CategoriesCompanion(
        isArchived: Value(archived),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Hard-deletes the category with [id].
  Future<void> deleteCategory(String id) async {
    await (delete(categories)..where((c) => c.id.equals(id))).go();
  }
}
