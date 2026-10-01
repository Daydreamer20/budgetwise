import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/recurring_rules.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/features/recurring/domain/upcoming_bills.dart';
import 'package:flutter_test/flutter_test.dart';

/// Hand-builds a rule row; the pure builder only reads the schedule and
/// template fields.
RecurringRule testRule({
  String id = 'rule-1',
  String? name = 'Rent',
  RecurrenceFrequency frequency = RecurrenceFrequency.monthly,
  int interval = 1,
  DateTime? startDate,
  DateTime? endDate,
  int? maxOccurrences,
  RecurringMode mode = RecurringMode.autoPost,
  int amountMinor = 50000,
  String currencyCode = 'PHP',
}) => RecurringRule(
  id: id,
  name: name,
  type: TransactionType.expense,
  amountMinor: amountMinor,
  currencyCode: currencyCode,
  accountId: 'account-1',
  frequency: frequency,
  interval: interval,
  startDate: startDate ?? DateTime(2026, 9, 15),
  endDate: endDate,
  maxOccurrences: maxOccurrences,
  mode: mode,
  isActive: true,
  isSubscription: false,
  createdAt: DateTime(2026, 9, 15),
  updatedAt: DateTime(2026, 9, 15),
);

List<BillOccurrence> build({
  required DateTime now,
  required List<RecurringRule> rules,
  Map<String, Set<DateTime>> posted = const {},
  Map<String, Set<DateTime>> skipped = const {},
  Set<String> postable = const {},
}) => buildBillOccurrences(
  now: now,
  rules: rules,
  postedDueDatesByRule: posted,
  skippedDueDatesByRule: skipped,
  postableRuleIds: postable,
);

void main() {
  // Fixed "today" for the whole suite: 2026-10-01 (a Thursday).
  final now = DateTime(2026, 10, 1, 15, 30);

  group('buildBillOccurrences', () {
    test(
      'monthly rule yields one upcoming occurrence in the 30-day window',
      () {
        final rule = testRule();
        final bills = build(
          rules: [rule],
          posted: {
            'rule-1': {DateTime(2026, 9, 15)},
          },
          postable: {'rule-1'},
          now: now,
        );

        expect(bills, hasLength(1));
        expect(bills.single.dueDate, DateTime(2026, 10, 15));
        expect(bills.single.status, BillStatus.upcoming);
        expect(bills.single.canMarkPaid, isTrue);
      },
    );

    test('occurrences beyond 30 days are excluded', () {
      final rule = testRule(
        frequency: RecurrenceFrequency.yearly,
        startDate: DateTime(2026, 8),
      );
      final bills = build(rules: [rule], postable: {'rule-1'}, now: now);

      expect(bills, isEmpty);
    });

    test('ask-first rule surfaces the full overdue history', () {
      final rule = testRule(
        mode: RecurringMode.askFirst,
        frequency: RecurrenceFrequency.daily,
        startDate: DateTime(2026, 8),
      );
      final bills = build(rules: [rule], postable: {'rule-1'}, now: now);

      final overdue = bills
          .where((b) => b.status == BillStatus.overdue)
          .toList();
      // 2026-08-01 .. 2026-09-30 inclusive: 61 overdue occurrences.
      expect(overdue, hasLength(61));
      expect(overdue.first.dueDate, DateTime(2026, 8));
      expect(overdue.last.dueDate, DateTime(2026, 9, 30));
      for (final bill in overdue) {
        expect(bill.canMarkPaid, isTrue);
      }
    });

    test('auto-post overdue is bounded to the 30-day lookback', () {
      final rule = testRule(
        frequency: RecurrenceFrequency.daily,
        startDate: DateTime(2026, 8),
      );
      final bills = build(rules: [rule], postable: {'rule-1'}, now: now);

      final overdue = bills
          .where((b) => b.status == BillStatus.overdue)
          .toList();
      // 2026-09-01 .. 2026-09-30: 30 occurrences, nothing older.
      expect(overdue, hasLength(30));
      expect(overdue.first.dueDate, DateTime(2026, 9));
    });

    test('posted occurrences are paid, skipped ones are dropped', () {
      final rule = testRule(
        frequency: RecurrenceFrequency.daily,
        startDate: DateTime(2026, 9, 28),
      );
      final bills = build(
        rules: [rule],
        posted: {
          'rule-1': {DateTime(2026, 10, 5)},
        },
        skipped: {
          'rule-1': {DateTime(2026, 10, 6)},
        },
        postable: {'rule-1'},
        now: now,
      );

      // 09-28..09-30 overdue, 10-05 paid, 10-06 skipped (gone), the rest
      // of 10-01..10-31 upcoming.
      final byDate = {for (final b in bills) b.dueDate: b.status};
      expect(byDate[DateTime(2026, 9, 28)], BillStatus.overdue);
      expect(byDate[DateTime(2026, 9, 29)], BillStatus.overdue);
      expect(byDate[DateTime(2026, 9, 30)], BillStatus.overdue);
      expect(byDate[DateTime(2026, 10, 5)], BillStatus.paid);
      expect(byDate.containsKey(DateTime(2026, 10, 6)), isFalse);
      expect(byDate[DateTime(2026, 10)], BillStatus.upcoming);
      expect(byDate[DateTime(2026, 10, 31)], BillStatus.upcoming);
      expect(byDate.containsKey(DateTime(2026, 11)), isFalse);
      expect(
        bills.firstWhere((b) => b.status == BillStatus.paid).canMarkPaid,
        isFalse,
      );
    });

    test('unpostable rules never offer mark paid', () {
      final rule = testRule(frequency: RecurrenceFrequency.weekly);
      final bills = build(rules: [rule], now: now);

      expect(bills, isNotEmpty);
      for (final bill in bills) {
        expect(bill.canMarkPaid, isFalse);
      }
    });

    test('end date and max occurrences bound the window', () {
      final ended = testRule(
        startDate: DateTime(2025, 1, 5),
        endDate: DateTime(2025, 6, 5),
      );
      expect(build(rules: [ended], postable: {'rule-1'}, now: now), isEmpty);

      final capped = testRule(
        frequency: RecurrenceFrequency.daily,
        startDate: DateTime(2026, 9, 29),
        maxOccurrences: 2,
      );
      final bills = build(rules: [capped], postable: {'rule-1'}, now: now);
      expect(bills.map((b) => b.dueDate), [
        DateTime(2026, 9, 29),
        DateTime(2026, 9, 30),
      ]);
    });

    test('results are ordered overdue, upcoming, paid — oldest first', () {
      final rule = testRule(
        mode: RecurringMode.askFirst,
        frequency: RecurrenceFrequency.daily,
        startDate: DateTime(2026, 9, 28),
      );
      final bills = build(
        rules: [rule],
        posted: {
          'rule-1': {DateTime(2026, 10, 5)},
        },
        postable: {'rule-1'},
        now: now,
      );

      final statuses = bills.map((b) => b.status).toList();
      final firstUpcoming = statuses.indexOf(BillStatus.upcoming);
      final firstPaid = statuses.indexOf(BillStatus.paid);
      expect(
        statuses.sublist(0, firstUpcoming),
        everyElement(BillStatus.overdue),
      );
      expect(
        statuses.sublist(firstUpcoming, firstPaid),
        everyElement(BillStatus.upcoming),
      );
      expect(statuses.sublist(firstPaid), everyElement(BillStatus.paid));
      for (final status in BillStatus.values) {
        final dates = bills
            .where((b) => b.status == status)
            .map((b) => b.dueDate)
            .toList();
        expect(dates, orderedEquals(dates..sort()));
      }
    });

    test('a rule starting in the future yields only upcoming occurrences', () {
      final rule = testRule(startDate: DateTime(2026, 10, 10));
      final bills = build(rules: [rule], postable: {'rule-1'}, now: now);

      expect(bills, hasLength(1));
      expect(bills.single.dueDate, DateTime(2026, 10, 10));
      expect(bills.single.status, BillStatus.upcoming);
    });
  });
}
