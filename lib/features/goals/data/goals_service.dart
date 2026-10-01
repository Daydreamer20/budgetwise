import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/money/currency.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:drift/drift.dart';
import 'package:meta/meta.dart';

/// Thrown when a [GoalDraft] or [ContributionDraft] fails validation.
///
/// Carries a plain-English message for logs and tests; UI layers map the
/// failure to a localized string before showing it.
class GoalValidationException implements Exception {
  /// Creates the exception with [message].
  const new(this.message);

  /// What failed validation.
  final String message;

  @override
  String toString() => 'GoalValidationException: $message';
}

/// The data needed to create or update a savings goal.
///
/// Amounts are integer minor units of [currencyCode]; the icon and color
/// follow the category-pack convention (decimal codepoint string and
/// `"#RRGGBB"`, both nullable).
@immutable
class GoalDraft {
  /// Creates a goal draft.
  const new({
    required this.name,
    required this.targetAmountMinor,
    required this.currencyCode,
    this.targetDate,
    this.linkedAccountId,
    this.icon,
    this.color,
  });

  /// Display name; must be non-blank.
  final String name;

  /// Target amount in minor units; must be positive.
  final int targetAmountMinor;

  /// ISO 4217 currency code; must be supported.
  final String currencyCode;

  /// Optional deadline (date-only); null = open-ended.
  final DateTime? targetDate;

  /// Account the goal is notionally saved in; must exist when set.
  final String? linkedAccountId;

  /// Material icon codepoint as a decimal string; null = default icon.
  final String? icon;

  /// Opaque color as `"#RRGGBB"`; null = default color.
  final String? color;
}

/// The data needed to record a contribution or withdrawal.
///
/// [amountMinor] is signed: positive = contribution, negative =
/// withdrawal. A withdrawal may never exceed the saved total (no
/// overdraft). An optional [linkedTransactionId] ties the entry to a real
/// transaction, which must exist, not be soft-deleted, and use the goal's
/// currency.
@immutable
class ContributionDraft {
  /// Creates a contribution draft.
  const new({
    required this.goalId,
    required this.amountMinor,
    required this.date,
    this.note,
    this.linkedTransactionId,
  });

  /// The goal this entry belongs to.
  final String goalId;

  /// Signed amount in minor units of the goal's currency; must be
  /// non-zero.
  final int amountMinor;

  /// The date the money moved (date-only).
  final DateTime date;

  /// Free-form note.
  final String? note;

  /// The real transaction this entry is linked to; null = manual entry.
  final String? linkedTransactionId;
}

/// Persists savings goals and their contributions.
///
/// Modeled on the transfer and budget services: every public method runs
/// validation and all database reads/writes inside **one** Drift
/// transaction, so a failure anywhere leaves zero rows behind. Throws
/// [GoalValidationException] on invalid input.
class GoalsService {
  /// Creates the service on the given database.
  const new(this._db);

  final AppDatabase _db;

  /// Validates [draft] and inserts the goal row.
  ///
  /// Returns the new row's id.
  Future<String> createGoal(GoalDraft draft) =>
      _db.transaction(() => _insertGoal(draft));

  /// Validates [draft] and rewrites the goal with [id].
  Future<void> updateGoal(String id, GoalDraft draft) =>
      _db.transaction(() => _updateGoal(id, draft));

  /// Archives or unarchives the goal with [id].
  Future<void> setGoalArchived(String id, {required bool archived}) =>
      _db.goalsDao.setGoalArchived(id, archived: archived);

  /// Hard-deletes the goal with [id] and all of its contributions.
  Future<void> deleteGoal(String id) => _db.goalsDao.deleteGoal(id);

  /// Validates [draft] and inserts the contribution.
  ///
  /// Returns the new row's id.
  Future<String> addContribution(ContributionDraft draft) =>
      _db.transaction(() => _insertContribution(draft));

  /// Validates [draft] and rewrites the contribution with [id].
  ///
  /// The contribution stays on its original goal — moving entries
  /// between goals is out of scope, so a draft naming a different goal
  /// is rejected.
  Future<void> updateContribution(String id, ContributionDraft draft) =>
      _db.transaction(() => _updateContribution(id, draft));

  /// Hard-deletes the contribution with [id].
  Future<void> deleteContribution(String id) =>
      _db.goalsDao.deleteContribution(id);

  Future<String> _insertGoal(GoalDraft draft) async {
    await _validateGoalDraft(draft);
    return await _db.goalsDao.createGoal(
      name: draft.name.trim(),
      targetAmountMinor: draft.targetAmountMinor,
      currencyCode: draft.currencyCode,
      targetDate: draft.targetDate == null ? null : dateOnly(draft.targetDate!),
      linkedAccountId: draft.linkedAccountId,
      icon: draft.icon,
      color: draft.color,
    );
  }

  Future<void> _updateGoal(String id, GoalDraft draft) async {
    final existing = await _db.goalsDao.getGoal(id);
    if (existing == null) {
      throw GoalValidationException('Unknown goal $id');
    }
    await _validateGoalDraft(draft);
    await _db.goalsDao.updateGoal(
      id,
      GoalsCompanion(
        name: Value(draft.name.trim()),
        targetAmountMinor: Value(draft.targetAmountMinor),
        currencyCode: Value(draft.currencyCode),
        targetDate: Value(
          draft.targetDate == null ? null : dateOnly(draft.targetDate!),
        ),
        linkedAccountId: Value(draft.linkedAccountId),
        icon: Value(draft.icon),
        color: Value(draft.color),
      ),
    );
  }

  /// Validates a goal draft's fields.
  Future<void> _validateGoalDraft(GoalDraft draft) async {
    if (draft.name.trim().isEmpty) {
      throw const GoalValidationException('Goal name must not be blank');
    }
    if (draft.targetAmountMinor <= 0) {
      throw GoalValidationException(
        'targetAmountMinor must be positive, got ${draft.targetAmountMinor}',
      );
    }
    if (!Currencies.isSupported(draft.currencyCode)) {
      throw GoalValidationException(
        'Unsupported currency code: ${draft.currencyCode}',
      );
    }
    final icon = draft.icon;
    if (icon != null && int.tryParse(icon) == null) {
      throw GoalValidationException('Invalid icon codepoint: $icon');
    }
    final color = draft.color;
    if (color != null && !_colorHex.hasMatch(color)) {
      throw GoalValidationException('Invalid color hex: $color');
    }
    final accountId = draft.linkedAccountId;
    if (accountId != null) {
      final account = await _db.accountsDao.getAccount(accountId);
      if (account == null) {
        throw GoalValidationException('Unknown linked account $accountId');
      }
    }
  }

  Future<String> _insertContribution(ContributionDraft draft) async {
    final goal = await _loadGoal(draft.goalId);
    await _validateContributionDraft(draft, goal);
    return await _db.goalsDao.addContribution(
      goalId: draft.goalId,
      amountMinor: draft.amountMinor,
      date: dateOnly(draft.date),
      note: _nullIfBlank(draft.note),
      linkedTransactionId: draft.linkedTransactionId,
    );
  }

  Future<void> _updateContribution(String id, ContributionDraft draft) async {
    final existing = await _db.goalsDao.getContribution(id);
    if (existing == null) {
      throw GoalValidationException('Unknown contribution $id');
    }
    if (existing.goalId != draft.goalId) {
      throw const GoalValidationException(
        'Contributions cannot be moved between goals',
      );
    }
    final goal = await _loadGoal(draft.goalId);
    // The withdrawal cap is measured against the saved total *excluding*
    // the entry being rewritten, so editing a withdrawal's own amount
    // cannot fail its own cap.
    final savedExcluding =
        await _savedMinor(draft.goalId) - existing.amountMinor;
    await _validateContributionDraft(draft, goal, savedMinor: savedExcluding);
    await _db.goalsDao.updateContribution(
      id,
      GoalContributionsCompanion(
        amountMinor: Value(draft.amountMinor),
        date: Value(dateOnly(draft.date)),
        note: Value(_nullIfBlank(draft.note)),
        linkedTransactionId: Value(draft.linkedTransactionId),
      ),
    );
  }

  Future<Goal> _loadGoal(String goalId) async {
    final goal = await _db.goalsDao.getGoal(goalId);
    if (goal == null) {
      throw GoalValidationException('Unknown goal $goalId');
    }
    return goal;
  }

  /// The goal's saved total (signed sum of its contributions).
  Future<int> _savedMinor(String goalId) async {
    final contributions = await _db.goalsDao.getContributions(goalId);
    var saved = 0;
    for (final contribution in contributions) {
      saved += contribution.amountMinor;
    }
    return saved;
  }

  /// Validates a contribution draft against [goal].
  ///
  /// [savedMinor] overrides the freshly computed saved total — used when
  /// rewriting an entry so its own amount is excluded from the cap.
  Future<void> _validateContributionDraft(
    ContributionDraft draft,
    Goal goal, {
    int? savedMinor,
  }) async {
    if (draft.amountMinor == 0) {
      throw const GoalValidationException('amountMinor must be non-zero');
    }
    final linkedId = draft.linkedTransactionId;
    if (linkedId != null) {
      final transaction = await (_db.select(
        _db.transactions,
      )..where((t) => t.id.equals(linkedId))).getSingleOrNull();
      if (transaction == null || transaction.deletedAt != null) {
        throw GoalValidationException(
          'Linked transaction $linkedId does not exist',
        );
      }
      if (transaction.currencyCode != goal.currencyCode) {
        throw GoalValidationException(
          'Linked transaction currency ${transaction.currencyCode} does '
          'not match goal currency ${goal.currencyCode}',
        );
      }
    }
    if (draft.amountMinor < 0) {
      final saved = savedMinor ?? await _savedMinor(draft.goalId);
      if (saved + draft.amountMinor < 0) {
        throw GoalValidationException(
          'Withdrawal of ${-draft.amountMinor} exceeds saved total $saved',
        );
      }
    }
  }
}

/// `"#RRGGBB"` opaque colors (the category-pack convention).
final RegExp _colorHex = RegExp(r'^#[0-9A-Fa-f]{6}$');

String? _nullIfBlank(String? value) {
  if (value == null || value.trim().isEmpty) {
    return null;
  }
  return value;
}
