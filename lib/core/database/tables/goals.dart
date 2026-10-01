import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:drift/drift.dart';

/// Savings goals (PLAN.md Module G, G1–G4).
///
/// A goal has a target amount in [Goals.currencyCode] (integer minor units,
/// never `double`). The saved total is derived: the signed sum of the
/// goal's [GoalContributions] rows. Status is derived too — a goal is
/// complete when saved >= target — while [Goals.isArchived] is the
/// user-controlled shelf flag (see DECISIONS.md).
///
/// Index (v8 schema): [GoalContributions.goalId] for the per-goal
/// contribution streams and the saved-total aggregate.
@TableIndex(name: 'idx_goal_contributions_goal_id', columns: {#goalId})
class GoalContributions extends Table {
  /// UUID v4 primary key.
  TextColumn get id => text()();

  /// The goal this entry belongs to; deleting the goal deletes its
  /// entries (the DAO enforces the cascade in one transaction — SQLite
  /// foreign-key enforcement is off in this app, matching the
  /// `BudgetsDao.deleteBudget` precedent).
  TextColumn get goalId =>
      text().references(Goals, #id, onDelete: KeyAction.cascade)();

  /// Signed amount in minor units of the goal's currency: positive is a
  /// contribution, negative is a withdrawal (see DECISIONS.md).
  IntColumn get amountMinor => integer()();

  /// The date the money moved (date-only, local midnight).
  DateTimeColumn get date => dateTime()();

  /// Free-form note.
  TextColumn get note => text().nullable()();

  /// The real transaction this entry is linked to; null for manual
  /// entries. Detaches (SET NULL) when the transaction is hard-deleted;
  /// soft-deleted transactions detach via
  /// `GoalsDao.detachTransaction` (see DECISIONS.md).
  TextColumn get linkedTransactionId => text().nullable().references(
    Transactions,
    #id,
    onDelete: KeyAction.setNull,
  )();

  /// Row creation timestamp.
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Savings goals: name, target amount, optional target date, optional
/// linked account, icon/color.
class Goals extends Table {
  /// UUID v4 primary key.
  TextColumn get id => text()();

  /// Display name (e.g. "Emergency fund").
  TextColumn get name => text()();

  /// Target amount in minor units of [currencyCode]; positive.
  IntColumn get targetAmountMinor => integer()();

  /// ISO 4217 currency code of [targetAmountMinor]. Contributions are
  /// denominated in the goal's currency (see DECISIONS.md).
  TextColumn get currencyCode => text()();

  /// Optional target date (date-only, local midnight); null = no deadline.
  DateTimeColumn get targetDate => dateTime().nullable()();

  /// Account the goal is notionally saved in; null = not linked.
  TextColumn get linkedAccountId =>
      text().nullable().references(Accounts, #id)();

  /// Material icon codepoint as a decimal string (the category-pack
  /// convention); null = default icon.
  TextColumn get icon => text().nullable()();

  /// Opaque color as "#RRGGBB" (the category-pack convention);
  /// null = default color.
  TextColumn get color => text().nullable()();

  /// User-archived goals stay stored but leave the active list.
  /// Completion is derived from progress, not stored (see DECISIONS.md).
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();

  /// Row creation timestamp.
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  /// Row last-update timestamp (maintained by the DAOs).
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}
