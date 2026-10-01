import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:drift/drift.dart';

/// How often a recurring rule produces occurrences.
///
/// Biweekly (and any other multiple) is expressed as [weekly] with
/// `interval: 2`; there is no separate biweekly frequency — one frequency
/// plus an integer interval covers every multiple cleanly.
enum RecurrenceFrequency {
  /// Every [RecurringRules.interval] days.
  daily,

  /// Every [RecurringRules.interval] weeks, on the start date's weekday.
  weekly,

  /// Every [RecurringRules.interval] months, on the start date's day of
  /// month, clamped to the month's last day when the month is shorter
  /// (e.g. the 31st becomes Feb 28/29 — the anchor day is preserved for
  /// later months, not walked forward from the clamped date).
  monthly,

  /// Every [RecurringRules.interval] years, on the start date's month and
  /// day (Feb 29 clamps to Feb 28 in non-leap years, and returns to
  /// Feb 29 on the next leap year).
  yearly,
}

/// What the engine does when an occurrence of a rule becomes due.
enum RecurringMode {
  /// Post the transaction silently.
  autoPost,

  /// Surface the occurrence for confirmation (and editing) before posting.
  askFirst,
}

/// Recurring rules: transaction templates plus schedules.
///
/// The template fields mirror the [Transactions] columns an occurrence
/// needs: [type], [amountMinor], [currencyCode], [accountId], optional
/// [toAccountId] (recurring transfers only), optional [categoryId],
/// [payee], [note]. The schedule is [frequency] × [interval] starting at
/// [startDate], optionally bounded by [endDate] and/or [maxOccurrences].
///
/// Schedule semantics live in the pure `ScheduleGenerator`
/// (`features/recurring/domain/schedule_generator.dart`); this table
/// stores only the parameters. Occurrence state (which dates were already
/// posted) is derived from [Transactions] rows carrying the rule id in
/// `recurringRuleId`, so there is no mutable counter column to drift.
class RecurringRules extends Table {
  /// UUID v4 primary key.
  TextColumn get id => text()();

  /// Display name (e.g. "Rent", "Netflix"); null means "unnamed rule".
  TextColumn get name => text().nullable()();

  /// Expense, income, or transfer — stored as the enum name.
  TextColumn get type => textEnum<TransactionType>()();

  /// Amount in minor units of [currencyCode] for each occurrence; positive.
  IntColumn get amountMinor => integer()();

  /// ISO 4217 currency code of [amountMinor].
  TextColumn get currencyCode => text()();

  /// Account the money leaves (expense/transfer) or enters (income).
  @ReferenceName('ruleSourceAccount')
  TextColumn get accountId => text().references(Accounts, #id)();

  /// Destination account for recurring transfers; null otherwise.
  @ReferenceName('ruleDestinationAccount')
  TextColumn get toAccountId => text().nullable().references(Accounts, #id)();

  /// Category for expense/income occurrences; null for transfers and
  /// uncategorized entries.
  TextColumn get categoryId => text().nullable().references(Categories, #id)();

  /// Payee template free text.
  TextColumn get payee => text().nullable()();

  /// Note template free text.
  TextColumn get note => text().nullable()();

  /// Recurrence unit — stored as the enum name.
  TextColumn get frequency => textEnum<RecurrenceFrequency>()();

  /// Units between occurrences; >= 1 (biweekly = weekly with interval 2).
  IntColumn get interval => integer().withDefault(const Constant(1))();

  /// First occurrence date (date-only, local midnight).
  DateTimeColumn get startDate => dateTime()();

  /// Last allowed occurrence date, inclusive; null = no date bound.
  DateTimeColumn get endDate => dateTime().nullable()();

  /// Maximum number of occurrences; null = unbounded.
  IntColumn get maxOccurrences => integer().nullable()();

  /// Auto-post or ask-first — stored as the enum name.
  TextColumn get mode => textEnum<RecurringMode>()();

  /// Paused rules stay stored but the engine skips them.
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();

  /// Whether this rule is a subscription: flagged subscriptions appear in
  /// the subscriptions view with monthly/yearly burn totals. Defaults to
  /// false; existing rows migrate as non-subscriptions.
  BoolColumn get isSubscription =>
      boolean().withDefault(const Constant(false))();

  /// Row creation timestamp.
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  /// Row last-update timestamp (maintained by the DAOs).
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}
