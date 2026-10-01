import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/recurring_rules.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/features/recurring/domain/subscriptions.dart';
import 'package:flutter_test/flutter_test.dart';

/// Hand-builds a rule row; the pure builder only reads the template,
/// schedule, and subscription-flag fields.
RecurringRule testSubRule({
  String id = 'rule-1',
  String? name = 'Netflix',
  TransactionType type = TransactionType.expense,
  int amountMinor = 150000,
  String currencyCode = 'PHP',
  RecurrenceFrequency frequency = RecurrenceFrequency.monthly,
  int interval = 1,
  bool isSubscription = true,
}) => RecurringRule(
  id: id,
  name: name,
  type: type,
  amountMinor: amountMinor,
  currencyCode: currencyCode,
  accountId: 'account-1',
  frequency: frequency,
  interval: interval,
  startDate: DateTime(2026, 9, 15),
  mode: RecurringMode.autoPost,
  isActive: true,
  isSubscription: isSubscription,
  createdAt: DateTime(2026, 9, 15),
  updatedAt: DateTime(2026, 9, 15),
);

void main() {
  group('monthlyEquivalentMinor', () {
    test('monthly rules are exact', () {
      expect(
        monthlyEquivalentMinor(
          amountMinor: 150000,
          frequency: RecurrenceFrequency.monthly,
          interval: 1,
        ),
        150000,
      );
    });

    test('monthly interval 2 halves the amount', () {
      expect(
        monthlyEquivalentMinor(
          amountMinor: 6000,
          frequency: RecurrenceFrequency.monthly,
          interval: 2,
        ),
        3000,
      );
    });

    test('yearly rules divide by 12', () {
      expect(
        monthlyEquivalentMinor(
          amountMinor: 12000,
          frequency: RecurrenceFrequency.yearly,
          interval: 1,
        ),
        1000,
      );
    });

    test('yearly division rounds half-up', () {
      // 10000 / 12 = 833.33 -> 833.
      expect(
        monthlyEquivalentMinor(
          amountMinor: 10000,
          frequency: RecurrenceFrequency.yearly,
          interval: 1,
        ),
        833,
      );
      // 10006 / 12 = 833.83 -> 834.
      expect(
        monthlyEquivalentMinor(
          amountMinor: 10006,
          frequency: RecurrenceFrequency.yearly,
          interval: 1,
        ),
        834,
      );
      // 6 / 12 = 0.5 -> 1 (exact half rounds up).
      expect(
        monthlyEquivalentMinor(
          amountMinor: 6,
          frequency: RecurrenceFrequency.yearly,
          interval: 1,
        ),
        1,
      );
    });

    test('yearly interval 2 divides by 24', () {
      expect(
        monthlyEquivalentMinor(
          amountMinor: 24000,
          frequency: RecurrenceFrequency.yearly,
          interval: 2,
        ),
        1000,
      );
    });

    test('weekly rules use 52 weeks per year', () {
      // 1200 * 52 / 12 = 5200 exactly.
      expect(
        monthlyEquivalentMinor(
          amountMinor: 1200,
          frequency: RecurrenceFrequency.weekly,
          interval: 1,
        ),
        5200,
      );
      // 100 * 52 / 12 = 433.33 -> 433.
      expect(
        monthlyEquivalentMinor(
          amountMinor: 100,
          frequency: RecurrenceFrequency.weekly,
          interval: 1,
        ),
        433,
      );
    });

    test('daily rules use 365 days per year', () {
      // 1200 * 365 / 12 = 36500 exactly.
      expect(
        monthlyEquivalentMinor(
          amountMinor: 1200,
          frequency: RecurrenceFrequency.daily,
          interval: 1,
        ),
        36500,
      );
      // 100 * 365 / 12 = 3041.67 -> 3042.
      expect(
        monthlyEquivalentMinor(
          amountMinor: 100,
          frequency: RecurrenceFrequency.daily,
          interval: 1,
        ),
        3042,
      );
    });

    test('interval below 1 throws', () {
      expect(
        () => monthlyEquivalentMinor(
          amountMinor: 100,
          frequency: RecurrenceFrequency.monthly,
          interval: 0,
        ),
        throwsArgumentError,
      );
    });
  });

  group('yearlyEquivalentMinor', () {
    test('yearly rules are exact', () {
      expect(
        yearlyEquivalentMinor(
          amountMinor: 10000,
          frequency: RecurrenceFrequency.yearly,
          interval: 1,
        ),
        10000,
      );
    });

    test('monthly rules multiply by 12', () {
      expect(
        yearlyEquivalentMinor(
          amountMinor: 1000,
          frequency: RecurrenceFrequency.monthly,
          interval: 1,
        ),
        12000,
      );
    });

    test('monthly interval 3 scales by 12/3', () {
      expect(
        yearlyEquivalentMinor(
          amountMinor: 9000,
          frequency: RecurrenceFrequency.monthly,
          interval: 3,
        ),
        36000,
      );
    });

    test('weekly and daily use 52/365 per year', () {
      expect(
        yearlyEquivalentMinor(
          amountMinor: 100,
          frequency: RecurrenceFrequency.weekly,
          interval: 1,
        ),
        5200,
      );
      expect(
        yearlyEquivalentMinor(
          amountMinor: 100,
          frequency: RecurrenceFrequency.daily,
          interval: 1,
        ),
        36500,
      );
    });

    test('a yearly amount is never distorted by monthly rounding', () {
      // 100 / 12 rounds to 8 monthly, but the yearly figure stays 100.
      expect(
        yearlyEquivalentMinor(
          amountMinor: 100,
          frequency: RecurrenceFrequency.yearly,
          interval: 1,
        ),
        100,
      );
      expect(
        monthlyEquivalentMinor(
          amountMinor: 100,
          frequency: RecurrenceFrequency.yearly,
          interval: 1,
        ),
        8,
      );
    });

    test('interval below 1 throws', () {
      expect(
        () => yearlyEquivalentMinor(
          amountMinor: 100,
          frequency: RecurrenceFrequency.yearly,
          interval: 0,
        ),
        throwsArgumentError,
      );
    });
  });

  group('buildSubscriptionsView', () {
    test('partitions flagged rules by frequency', () {
      final view = buildSubscriptionsView([
        testSubRule(id: 'm'),
        testSubRule(id: 'y', frequency: RecurrenceFrequency.yearly),
        testSubRule(id: 'w', frequency: RecurrenceFrequency.weekly),
        testSubRule(id: 'd', frequency: RecurrenceFrequency.daily),
        testSubRule(id: 'plain', isSubscription: false),
      ]);

      expect(view.monthly.map((e) => e.rule.id), ['m']);
      expect(view.yearly.map((e) => e.rule.id), ['y']);
      expect(view.other.map((e) => e.rule.id), ['w', 'd']);
      expect(view.otherRules.map((r) => r.id), ['plain']);
      expect(view.isEmpty, isFalse);
      expect(view.hasNoSubscriptions, isFalse);
    });

    test('per-group and overall totals are per currency', () {
      final view = buildSubscriptionsView([
        testSubRule(id: 'm1'),
        testSubRule(id: 'm2', amountMinor: 5000, currencyCode: 'USD'),
        testSubRule(
          id: 'y1',
          amountMinor: 12000,
          frequency: RecurrenceFrequency.yearly,
        ),
      ]);

      expect(view.monthlyGroupByCurrency, {'PHP': 150000, 'USD': 5000});
      expect(view.yearlyGroupByCurrency, {'PHP': 12000});
      expect(view.otherGroupByCurrency, isEmpty);
      // Monthly burn: 150000 + 12000/12 (1000) PHP, 5000 USD.
      expect(view.monthlyBurnByCurrency, {'PHP': 151000, 'USD': 5000});
      // Yearly burn: 150000*12 + 12000 PHP, 5000*12 USD.
      expect(view.yearlyBurnByCurrency, {'PHP': 1812000, 'USD': 60000});
    });

    test('other group totals use the monthly equivalent', () {
      final view = buildSubscriptionsView([
        testSubRule(
          id: 'w',
          amountMinor: 10000,
          frequency: RecurrenceFrequency.weekly,
        ),
      ]);
      // 10000 * 52 / 12 = 43333.33 -> 43333.
      expect(view.otherGroupByCurrency, {'PHP': 43333});
      expect(view.monthlyBurnByCurrency, {'PHP': 43333});
      expect(view.yearlyBurnByCurrency, {'PHP': 520000});
    });

    test('all rule types are included when flagged', () {
      final view = buildSubscriptionsView([
        testSubRule(id: 'exp'),
        testSubRule(id: 'inc', type: TransactionType.income),
      ]);
      expect(view.monthly, hasLength(2));
    });

    test('empty and no-subscription states', () {
      expect(buildSubscriptionsView([]).isEmpty, isTrue);
      expect(buildSubscriptionsView([]).hasNoSubscriptions, isTrue);

      final view = buildSubscriptionsView([
        testSubRule(id: 'plain', isSubscription: false),
      ]);
      expect(view.isEmpty, isFalse);
      expect(view.hasNoSubscriptions, isTrue);
      expect(view.monthlyBurnByCurrency, isEmpty);
      expect(view.yearlyBurnByCurrency, isEmpty);
    });
  });
}
