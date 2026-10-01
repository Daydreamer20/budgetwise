import 'dart:convert';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/budgets.dart';
import 'package:budgetwise/core/money/currency.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/budgets/domain/budget_periods.dart';
import 'package:drift/drift.dart';
import 'package:meta/meta.dart';

/// Thrown when a budget draft fails validation.
///
/// Carries a plain-English message for logs and tests; UI layers map the
/// failure to a localized string before showing it.
class BudgetValidationException implements Exception {
  /// Creates the exception with [message].
  const new(this.message);

  /// What failed validation.
  final String message;

  @override
  String toString() => 'BudgetValidationException: $message';
}

/// One per-category allocation of a budget draft.
///
/// Amounts are integer minor units of the budget's currency; each must be
/// positive and category ids must be distinct within a draft.
@immutable
class BudgetAllocationDraft {
  /// Creates an allocation draft.
  const new({required this.categoryId, required this.allocatedMinor});

  /// The allocated category's id.
  final String categoryId;

  /// Allocated amount in budget-currency minor units; must be positive.
  final int allocatedMinor;
}

/// The data needed to create or replace a budget.
///
/// The service validates every draft: positive total, supported currency,
/// period fields consistent with the period type, scope/allocation-count
/// rules, and well-formed alert thresholds. Nothing is written when
/// validation fails, and every public method runs inside one Drift
/// transaction.
@immutable
class BudgetDraft {
  /// Creates a budget draft.
  const new({
    required this.scope,
    required this.amountMinor,
    required this.currencyCode,
    required this.periodType,
    required this.anchorStartDate,
    this.name,
    this.customEndDate,
    this.monthStartDay,
    this.rolloverEnabled = false,
    this.alertThresholds,
    this.allocations = const <BudgetAllocationDraft>[],
  });

  /// Creates a [BudgetDraft] prefilled from the stored [budget] and its
  /// [allocations]: the "Use as template" flow for one-time budgets.
  ///
  /// The draft keeps the source's dates, amounts, scope, and allocations
  /// so the user can adjust them before saving a new budget.
  factory fromBudget(Budget budget, List<BudgetCategory> allocations) {
    return BudgetDraft(
      name: budget.name,
      scope: budget.scope,
      amountMinor: budget.amountMinor,
      currencyCode: budget.currencyCode,
      periodType: budget.periodType,
      anchorStartDate: budget.anchorStartDate,
      customEndDate: budget.customEndDate,
      monthStartDay: budget.monthStartDay,
      rolloverEnabled: budget.rolloverEnabled,
      alertThresholds: budget.alertThresholdsJson == null
          ? null
          : BudgetService._decodeThresholds(budget.alertThresholdsJson),
      allocations: [
        for (final allocation in allocations)
          BudgetAllocationDraft(
            categoryId: allocation.categoryId,
            allocatedMinor: allocation.allocatedMinor,
          ),
      ],
    );
  }

  /// Display name; null means "unnamed budget".
  final String? name;

  /// What the budget covers (overall / one category / several).
  final BudgetScope scope;

  /// Total budget amount in minor units; must be positive.
  final int amountMinor;

  /// ISO 4217 currency code; must be supported.
  final String currencyCode;

  /// Monthly, weekly, or custom.
  final BudgetPeriodType periodType;

  /// Anchor date: the month/week containing it, or the custom range's
  /// start.
  final DateTime anchorStartDate;

  /// End of a custom range (inclusive); required exactly for custom.
  final DateTime? customEndDate;

  /// Month-start day (1–31) overriding the global setting for monthly
  /// budgets; null means "use the global setting".
  final int? monthStartDay;

  /// Whether leftover/overspend rolls into the next period.
  final bool rolloverEnabled;

  /// Alert thresholds as decimals in (0, 1], e.g. `['0.5', '0.8', '1.0']`;
  /// null means "use the defaults".
  final List<String>? alertThresholds;

  /// Per-category allocations; scope rules decide how many are required.
  final List<BudgetAllocationDraft> allocations;
}

/// Validates budgets and persists them atomically.
///
/// Budgets are stored as [Budgets] rows with their allocations in
/// [BudgetCategories]. A budget's period is derived from
/// [BudgetPeriodInput] (see `budget_periods.dart`); this service only
/// persists, it does not compute progress.
class BudgetService {
  /// Creates the service on the given database.
  const new(this._db);

  final AppDatabase _db;

  /// Validates [draft] and inserts the budget with its allocations.
  ///
  /// Returns the new budget's id. Throws [BudgetValidationException] on
  /// invalid input. The budget row and all allocation rows are written in
  /// one Drift transaction: a failure anywhere leaves zero rows behind.
  Future<String> createBudget(BudgetDraft draft) =>
      _db.transaction(() => _insert(draft));

  /// Validates [draft] and rewrites the budget with [id].
  ///
  /// Allocations are replaced wholesale with [BudgetDraft.allocations].
  /// Same validation and atomicity guarantees as [createBudget]. Throws
  /// [BudgetValidationException] when no budget with [id] exists.
  Future<void> updateBudget(String id, BudgetDraft draft) =>
      _db.transaction(() => _update(id, draft));

  /// Archives or unarchives the budget with [id].
  Future<void> setBudgetArchived(String id, {required bool archived}) =>
      _db.budgetsDao.setBudgetArchived(id, archived: archived);

  /// Activates or deactivates the budget with [id].
  Future<void> setBudgetActive(String id, {required bool active}) =>
      _db.budgetsDao.setBudgetActive(id, active: active);

  /// Hard-deletes the budget with [id] and its allocations atomically.
  Future<void> deleteBudget(String id) => _db.budgetsDao.deleteBudget(id);

  /// Creates the next period's budget from the budget with [budgetId].
  ///
  /// Copies name, scope, amount, currency, period type, month-start day,
  /// rollover flag, and alert thresholds; the copy's anchor is the next
  /// period per [nextBudgetPeriod] and its allocations are copied
  /// unchanged. The source budget is left untouched (stays active, keeps
  /// its history — archive it separately when desired). Returns the new
  /// budget's id. Throws [BudgetValidationException] when no budget with
  /// [budgetId] exists. The copy is written in one Drift transaction.
  Future<String> copyLastPeriod(String budgetId) =>
      _db.transaction(() => _copy(budgetId));

  /// Whether a next-period copy of the budget with [budgetId] already
  /// exists.
  ///
  /// A copy "already exists" when another budget matches every field the
  /// copy would have: name, period type, anchor start date, custom end
  /// date, and month-start day. Archived and inactive budgets count —
  /// copying again would still produce a confusing duplicate. Returns
  /// false when no budget with [budgetId] exists. The UI consults this
  /// before [copyLastPeriod] and shows a localized message instead of
  /// duplicating (see DECISIONS.md).
  Future<bool> nextPeriodCopyExists(String budgetId) async {
    final source = await _db.budgetsDao.getBudget(budgetId);
    if (source == null) return false;
    final next = nextBudgetPeriod(
      BudgetPeriodInput(
        periodType: source.periodType,
        anchorStartDate: source.anchorStartDate,
        customEndDate: source.customEndDate,
        monthStartDay: source.monthStartDay ?? 1,
      ),
    );
    final candidates = await _db.budgetsDao.getBudgets(
      includeArchived: true,
      includeInactive: true,
    );
    // A copy would carry customEndDate only for custom budgets.
    final expectedEnd = source.periodType == BudgetPeriodType.custom
        ? next.end
        : null;
    return candidates.any((b) {
      final candidateEnd = b.customEndDate == null
          ? null
          : dateOnly(b.customEndDate!);
      return b.id != budgetId &&
          b.name == source.name &&
          b.periodType == source.periodType &&
          dateOnly(b.anchorStartDate) == next.start &&
          candidateEnd == expectedEnd &&
          b.monthStartDay == source.monthStartDay;
    });
  }

  Future<String> _insert(BudgetDraft draft) async {
    _validate(draft);
    return await _insertValidated(draft);
  }

  Future<void> _update(String id, BudgetDraft draft) async {
    final existing = await _db.budgetsDao.getBudget(id);
    if (existing == null) {
      throw BudgetValidationException('Unknown budget $id');
    }
    _validate(draft);
    await _db.budgetsDao.updateBudget(
      id,
      BudgetsCompanion(
        name: Value(draft.name),
        scope: Value(draft.scope),
        amountMinor: Value(draft.amountMinor),
        currencyCode: Value(draft.currencyCode),
        periodType: Value(draft.periodType),
        anchorStartDate: Value(draft.anchorStartDate),
        customEndDate: Value(draft.customEndDate),
        monthStartDay: Value(draft.monthStartDay),
        rolloverEnabled: Value(draft.rolloverEnabled),
        alertThresholdsJson: Value(_encodeThresholds(draft.alertThresholds)),
      ),
    );
    // Replace allocations wholesale.
    for (final allocation in await _db.budgetsDao.getAllocations(id)) {
      await _db.budgetsDao.removeAllocation(allocation.id);
    }
    await _insertAllocations(id, draft.allocations);
  }

  Future<String> _copy(String budgetId) async {
    final source = await _db.budgetsDao.getBudget(budgetId);
    if (source == null) {
      throw BudgetValidationException('Unknown budget $budgetId');
    }
    final allocations = await _db.budgetsDao.getAllocations(budgetId);
    final next = nextBudgetPeriod(
      BudgetPeriodInput(
        periodType: source.periodType,
        anchorStartDate: source.anchorStartDate,
        customEndDate: source.customEndDate,
        monthStartDay: source.monthStartDay ?? 1,
      ),
    );
    return await _insertValidated(
      BudgetDraft(
        name: source.name,
        scope: source.scope,
        amountMinor: source.amountMinor,
        currencyCode: source.currencyCode,
        periodType: source.periodType,
        anchorStartDate: next.start,
        // Preserve the custom range exactly for custom budgets.
        customEndDate: source.periodType == BudgetPeriodType.custom
            ? next.end
            : null,
        monthStartDay: source.monthStartDay,
        rolloverEnabled: source.rolloverEnabled,
        alertThresholds: _decodeThresholds(source.alertThresholdsJson),
        allocations: [
          for (final a in allocations)
            BudgetAllocationDraft(
              categoryId: a.categoryId,
              allocatedMinor: a.allocatedMinor,
            ),
        ],
      ),
    );
  }

  /// Inserts a budget whose [BudgetDraft] has already been validated.
  Future<String> _insertValidated(BudgetDraft draft) async {
    final id = await _db.budgetsDao.createBudget(
      name: draft.name,
      scope: draft.scope,
      amountMinor: draft.amountMinor,
      currencyCode: draft.currencyCode,
      periodType: draft.periodType,
      anchorStartDate: dateOnly(draft.anchorStartDate),
      customEndDate: draft.customEndDate == null
          ? null
          : dateOnly(draft.customEndDate!),
      monthStartDay: draft.monthStartDay,
      rolloverEnabled: draft.rolloverEnabled,
      alertThresholdsJson: _encodeThresholds(draft.alertThresholds),
    );
    await _insertAllocations(id, draft.allocations);
    return id;
  }

  Future<void> _insertAllocations(
    String budgetId,
    List<BudgetAllocationDraft> allocations,
  ) async {
    for (final allocation in allocations) {
      await _db.budgetsDao.addAllocation(
        budgetId: budgetId,
        categoryId: allocation.categoryId,
        allocatedMinor: allocation.allocatedMinor,
      );
    }
  }

  /// Validates [draft]; throws [BudgetValidationException] describing the
  /// first problem found.
  static void _validate(BudgetDraft draft) {
    final name = draft.name;
    if (name != null && name.trim().isEmpty) {
      throw const BudgetValidationException('name must not be blank');
    }
    if (draft.amountMinor <= 0) {
      throw BudgetValidationException(
        'amountMinor must be positive, got ${draft.amountMinor}',
      );
    }
    if (!Currencies.isSupported(draft.currencyCode)) {
      throw BudgetValidationException(
        'Unsupported currency code ${draft.currencyCode}',
      );
    }
    final monthStartDay = draft.monthStartDay;
    if (monthStartDay != null && (monthStartDay < 1 || monthStartDay > 31)) {
      throw BudgetValidationException(
        'monthStartDay must be 1..31, got $monthStartDay',
      );
    }
    final customEnd = draft.customEndDate;
    switch (draft.periodType) {
      case BudgetPeriodType.monthly:
      case BudgetPeriodType.weekly:
        if (customEnd != null) {
          throw const BudgetValidationException(
            'customEndDate must be null for monthly/weekly budgets',
          );
        }
      case BudgetPeriodType.custom:
        if (customEnd == null) {
          throw const BudgetValidationException(
            'customEndDate is required for custom budgets',
          );
        }
        // One-time budgets need an explicit range: the end must be
        // strictly after the start (a single-day range is meaningless as
        // a budget period).
        if (!dateOnly(customEnd).isAfter(dateOnly(draft.anchorStartDate))) {
          throw const BudgetValidationException(
            'customEndDate must be after anchorStartDate',
          );
        }
    }
    final thresholds = draft.alertThresholds;
    if (thresholds != null) {
      if (thresholds.isEmpty) {
        throw const BudgetValidationException(
          'alertThresholds must not be empty',
        );
      }
      for (final threshold in thresholds) {
        if (!isValidAlertThreshold(threshold)) {
          throw BudgetValidationException(
            'Invalid alert threshold (expected decimals in (0, 1]): '
            '$threshold',
          );
        }
      }
    }
    final seen = <String>{};
    for (final allocation in draft.allocations) {
      if (allocation.allocatedMinor <= 0) {
        throw BudgetValidationException(
          'allocatedMinor must be positive, got '
          '${allocation.allocatedMinor}',
        );
      }
      if (!seen.add(allocation.categoryId)) {
        throw BudgetValidationException(
          'Duplicate allocation for category ${allocation.categoryId}',
        );
      }
    }
    switch (draft.scope) {
      case BudgetScope.overall:
        if (draft.allocations.isNotEmpty) {
          throw const BudgetValidationException(
            'overall budgets must not have allocations',
          );
        }
      case BudgetScope.category:
        if (draft.allocations.length != 1) {
          throw const BudgetValidationException(
            'category budgets need exactly one allocation',
          );
        }
      case BudgetScope.group:
        if (draft.allocations.isEmpty) {
          throw const BudgetValidationException(
            'group budgets need at least one allocation',
          );
        }
    }
  }

  static String? _encodeThresholds(List<String>? thresholds) =>
      thresholds == null ? null : jsonEncode(thresholds);

  static List<String>? _decodeThresholds(String? json) {
    if (json == null) return null;
    final decoded = jsonDecode(json);
    return [for (final t in decoded as List<dynamic>) t.toString()];
  }

  /// Whether [value] is a decimal in (0, 1], e.g. '0.5', '0.8', '1.0'.
  ///
  /// Pure string comparison — no doubles. The editor sheet pre-validates
  /// with this exact rule before building the draft.
  static bool isValidAlertThreshold(String value) {
    final match = RegExp(r'^(\d+)(?:\.(\d+))?$').firstMatch(value);
    if (match == null) return false;
    final whole = match.group(1)!.replaceFirst(RegExp('^0+'), '');
    final fraction = (match.group(2) ?? '').replaceAll(RegExp(r'0+$'), '');
    // (0, 1]: whole part is '' (0) with a non-empty fraction, or whole is
    // '1' with an all-zero fraction.
    if (whole.isEmpty) return fraction.isNotEmpty;
    return whole == '1' && fraction.isEmpty;
  }
}
