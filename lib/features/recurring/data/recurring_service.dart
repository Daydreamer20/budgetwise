import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/recurring_rules.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/money/currency.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/recurring/domain/schedule_generator.dart';
import 'package:drift/drift.dart';
import 'package:meta/meta.dart';

/// Thrown when a [RecurringRuleDraft] fails validation.
///
/// Carries a plain-English message for logs and tests; UI layers map the
/// failure to a localized string before showing it. A dedicated exception
/// (never [ArgumentError]) so callers can catch it without tripping
/// `avoid_catching_errors`.
class RecurringValidationException implements Exception {
  /// Creates the exception with [message].
  const new(this.message);

  /// What failed validation.
  final String message;

  @override
  String toString() => 'RecurringValidationException: $message';
}

/// The data needed to create or update a recurring rule.
///
/// Amounts are integer minor units of [currencyCode]. The schedule fields
/// ([frequency], [interval], [startDate], [endDate], [maxOccurrences])
/// mirror [RecurrenceSchedule]; [schedule] exposes the pure view.
@immutable
class RecurringRuleDraft {
  /// Creates a rule draft.
  const new({
    required this.type,
    required this.amountMinor,
    required this.currencyCode,
    required this.accountId,
    required this.frequency,
    required this.startDate,
    required this.mode,
    this.name,
    this.toAccountId,
    this.categoryId,
    this.payee,
    this.note,
    this.interval = 1,
    this.endDate,
    this.maxOccurrences,
    this.isActive = true,
    this.isSubscription = false,
  });

  /// Display name; null/blank means "unnamed rule".
  final String? name;

  /// Expense, income, or transfer.
  final TransactionType type;

  /// Amount per occurrence, in minor units of [currencyCode]; positive.
  final int amountMinor;

  /// ISO 4217 currency code; must be supported.
  final String currencyCode;

  /// Account the money leaves (expense/transfer) or enters (income).
  final String accountId;

  /// Destination account for recurring transfers; required exactly then,
  /// must be null otherwise, and must differ from [accountId].
  final String? toAccountId;

  /// Category for expense/income occurrences; must be null for transfers.
  final String? categoryId;

  /// Payee template free text.
  final String? payee;

  /// Note template free text.
  final String? note;

  /// Recurrence unit.
  final RecurrenceFrequency frequency;

  /// Units between occurrences; must be >= 1.
  final int interval;

  /// First occurrence date (time-of-day is stripped on write).
  final DateTime startDate;

  /// Last allowed occurrence date, inclusive (time-of-day stripped).
  final DateTime? endDate;

  /// Maximum number of occurrences; must be >= 1 when set.
  final int? maxOccurrences;

  /// Auto-post or ask-first.
  final RecurringMode mode;

  /// Whether the rule starts active (unpaused).
  final bool isActive;

  /// Whether the rule is flagged as a subscription (subscriptions view).
  final bool isSubscription;

  /// The pure schedule view of this draft.
  RecurrenceSchedule get schedule => RecurrenceSchedule(
    frequency: frequency,
    interval: interval,
    startDate: startDate,
    endDate: endDate,
    maxOccurrences: maxOccurrences,
  );
}

/// Persists recurring rules.
///
/// Every public write method validates the draft and runs all database
/// reads/writes inside **one** Drift transaction, so a failure anywhere
/// (unknown account, bad schedule, write error) leaves zero rows behind.
class RecurringService {
  /// Creates the service on the given database.
  const new(this._db);

  final AppDatabase _db;

  /// Validates [draft] and inserts the rule.
  ///
  /// Returns the new rule's id. Throws [RecurringValidationException] on
  /// invalid input. Nothing is written when validation fails.
  Future<String> createRule(RecurringRuleDraft draft) =>
      _db.transaction(() => _insert(draft));

  /// Validates [draft] and rewrites the rule with [id].
  ///
  /// Same validation and atomicity guarantees as [createRule]. Throws
  /// [RecurringValidationException] when no rule with [id] exists.
  Future<void> updateRule(String id, RecurringRuleDraft draft) =>
      _db.transaction(() => _update(id, draft));

  /// Activates or deactivates (pauses) the rule with [id].
  Future<void> setRuleActive(String id, {required bool active}) =>
      _db.recurringRulesDao.setRuleActive(id, active: active);

  /// Hard-deletes the rule with [id].
  ///
  /// Transactions already posted from the rule keep their `recurringRuleId`
  /// link; it simply stops resolving to a rule.
  Future<void> deleteRule(String id) => _db.recurringRulesDao.deleteRule(id);

  Future<String> _insert(RecurringRuleDraft draft) async {
    await _validate(draft);
    return await _db.recurringRulesDao.createRule(
      name: _nullIfBlank(draft.name),
      type: draft.type,
      amountMinor: draft.amountMinor,
      currencyCode: draft.currencyCode,
      accountId: draft.accountId,
      toAccountId: draft.toAccountId,
      categoryId: draft.categoryId,
      payee: _nullIfBlank(draft.payee),
      note: _nullIfBlank(draft.note),
      frequency: draft.frequency,
      interval: draft.interval,
      startDate: dateOnly(draft.startDate),
      endDate: draft.endDate == null ? null : dateOnly(draft.endDate!),
      maxOccurrences: draft.maxOccurrences,
      mode: draft.mode,
      isActive: draft.isActive,
      isSubscription: draft.isSubscription,
    );
  }

  Future<void> _update(String id, RecurringRuleDraft draft) async {
    final existing = await _db.recurringRulesDao.getRule(id);
    if (existing == null) {
      throw RecurringValidationException('Unknown recurring rule $id');
    }
    await _validate(draft);
    await _db.recurringRulesDao.updateRule(
      id,
      RecurringRulesCompanion(
        name: Value(_nullIfBlank(draft.name)),
        type: Value(draft.type),
        amountMinor: Value(draft.amountMinor),
        currencyCode: Value(draft.currencyCode),
        accountId: Value(draft.accountId),
        toAccountId: Value(draft.toAccountId),
        categoryId: Value(draft.categoryId),
        payee: Value(_nullIfBlank(draft.payee)),
        note: Value(_nullIfBlank(draft.note)),
        frequency: Value(draft.frequency),
        interval: Value(draft.interval),
        startDate: Value(dateOnly(draft.startDate)),
        endDate: Value(draft.endDate == null ? null : dateOnly(draft.endDate!)),
        maxOccurrences: Value(draft.maxOccurrences),
        mode: Value(draft.mode),
        isActive: Value(draft.isActive),
        isSubscription: Value(draft.isSubscription),
      ),
    );
  }

  /// Validates the draft's template fields against the database and its
  /// schedule fields via the pure [RecurrenceSchedule] rules.
  Future<void> _validate(RecurringRuleDraft draft) async {
    if (draft.amountMinor <= 0) {
      throw RecurringValidationException(
        'Amount must be positive, got ${draft.amountMinor}',
      );
    }
    if (!Currencies.isSupported(draft.currencyCode)) {
      throw RecurringValidationException(
        'Unsupported currency ${draft.currencyCode}',
      );
    }
    final account = await _db.accountsDao.getAccount(draft.accountId);
    if (account == null) {
      throw RecurringValidationException('Unknown account ${draft.accountId}');
    }
    if (draft.type == TransactionType.transfer) {
      final toId = draft.toAccountId;
      if (toId == null) {
        throw const RecurringValidationException(
          'Recurring transfers need a destination account',
        );
      }
      if (toId == draft.accountId) {
        throw const RecurringValidationException(
          'Destination account must differ from the source account',
        );
      }
      final toAccount = await _db.accountsDao.getAccount(toId);
      if (toAccount == null) {
        throw RecurringValidationException('Unknown account $toId');
      }
      if (draft.categoryId != null) {
        throw const RecurringValidationException(
          'Recurring transfers cannot carry a category',
        );
      }
    } else {
      if (draft.toAccountId != null) {
        throw const RecurringValidationException(
          'Only transfers take a destination account',
        );
      }
      final categoryId = draft.categoryId;
      if (categoryId != null) {
        final category = await _db.categoriesDao.getCategory(categoryId);
        if (category == null) {
          throw RecurringValidationException('Unknown category $categoryId');
        }
      }
    }
    // Schedule bounds mirror the pure generator's contract
    // ([RecurrenceSchedule]) so an invalid schedule can never be persisted.
    if (draft.interval < 1) {
      throw RecurringValidationException(
        'Interval must be >= 1, got ${draft.interval}',
      );
    }
    final maxOccurrences = draft.maxOccurrences;
    if (maxOccurrences != null && maxOccurrences < 1) {
      throw RecurringValidationException(
        'maxOccurrences must be >= 1 when set, got $maxOccurrences',
      );
    }
    final endDate = draft.endDate;
    if (endDate != null &&
        dateOnly(endDate).isBefore(dateOnly(draft.startDate))) {
      throw const RecurringValidationException(
        'endDate must not be before startDate',
      );
    }
  }

  static String? _nullIfBlank(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }
}
