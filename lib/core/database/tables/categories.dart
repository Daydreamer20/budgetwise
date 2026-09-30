import 'package:drift/drift.dart';

/// Whether a category classifies income or expenses.
enum CategoryKind {
  /// Income category (e.g. Salary).
  income,

  /// Expense category (e.g. Groceries).
  expense,
}

/// Transaction categories, optionally nested two levels deep.
///
/// Two-level nesting is enforced in the use-case layer, not the database:
/// a category with a [parentId] is a sub-category.
class Categories extends Table {
  /// UUID v4 primary key.
  TextColumn get id => text()();

  /// UUID of the parent category; null for top-level categories.
  TextColumn get parentId => text().nullable().references(Categories, #id)();

  /// Display name, e.g. "Groceries".
  TextColumn get name => text()();

  /// Income or expense classification, stored as the enum name.
  TextColumn get kind => textEnum<CategoryKind>()();

  /// Icon key; null for default.
  TextColumn get icon => text().nullable()();

  /// Hex color, e.g. "#0B6E4F"; null for default.
  TextColumn get color => text().nullable()();

  /// Archived categories are hidden from pickers but keep their history.
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();

  /// Manual ordering within the kind (ascending).
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  /// Row creation timestamp.
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  /// Row last-update timestamp (maintained by the DAOs).
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}
