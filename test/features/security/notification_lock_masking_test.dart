import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/budgets/domain/thresholds.dart';
import 'package:budgetwise/features/notifications/data/notification_channels.dart';
import 'package:budgetwise/features/notifications/data/notification_payload.dart';
import 'package:budgetwise/features/notifications/data/notification_providers.dart';
import 'package:budgetwise/features/notifications/data/notification_scheduler.dart';
import 'package:budgetwise/features/notifications/data/notification_strings.dart';
import 'package:budgetwise/features/security/data/lock_settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../core/database/test_database.dart';
import '../notifications/fake_notifications_service.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Manila'));
  });

  group('MaskedNotificationStrings', () {
    const strings = MaskedNotificationStrings();

    test('every title is the generic locked title', () {
      expect(strings.billReminderTitle('Rent'), strings.lockedTitle());
      expect(strings.budgetAlertTitle(), strings.lockedTitle());
      expect(strings.digestTitle(weekly: true), strings.lockedTitle());
      expect(strings.recurringPostedTitle(), strings.lockedTitle());
      expect(strings.askFirstSummaryTitle(), strings.lockedTitle());
      expect(strings.goalMilestoneTitle(), strings.lockedTitle());
    });

    test('every body is the generic locked body', () {
      expect(
        strings.billReminderBody(amount: '₱1,000', daysUntilDue: 3),
        strings.lockedBody(),
      );
      expect(
        strings.budgetAlertBody(budgetName: 'Groceries', thresholdBps: 8000),
        strings.lockedBody(),
      );
      expect(strings.digestSpendPart('₱5,000'), strings.lockedBody());
      expect(strings.digestNoSpendPart(), strings.lockedBody());
      expect(strings.recurringPostedBody(3), strings.lockedBody());
      expect(strings.askFirstSummaryBody(2), strings.lockedBody());
      expect(
        strings.goalMilestoneBody(
          goalName: 'Emergency fund',
          milestoneBps: 5000,
        ),
        strings.lockedBody(),
      );
    });

    test('masked text leaks no amounts, names, or counts', () {
      final title = strings.budgetAlertTitle();
      final body = strings.budgetAlertBody(
        budgetName: 'Groceries',
        thresholdBps: 8000,
      );
      expect(title, isNot(contains('Groceries')));
      expect(body, isNot(contains('Groceries')));
      expect(body, isNot(contains('80')));
    });
  });

  group('notification lock masking (scheduler)', () {
    late ProviderContainer container;
    late FakeNotificationsService fake;

    setUp(() async {
      final db = openTestDatabase();
      addTearDown(db.close);
      fake = FakeNotificationsService();
      container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          notificationsServiceProvider.overrideWithValue(fake),
        ],
      );
      addTearDown(container.dispose);
      // Enable the budget-alerts channel (master switch on by default).
      await container
          .read(notificationSettingsProvider)
          .setTypeEnabled(NotificationChannelId.budgetAlerts, enabled: true);
    });

    ThresholdEvent event() => ThresholdEvent(
      budgetId: 'budget-1',
      budgetName: 'Groceries',
      thresholdBps: 8000,
      percentUsedBps: 8500,
      periodStart: DateTime(2026, 10),
    );

    test(
      'masks title/body but keeps the payload when the lock is enabled',
      () async {
        await container
            .read(lockSettingsProvider)
            .setLockEnabled(enabled: true);

        await container.read(notificationSchedulerProvider).notifyBudgetAlerts(
          <ThresholdEvent>[event()],
        );

        expect(fake.scheduled, hasLength(1));
        final scheduled = fake.scheduled.single;
        const masked = MaskedNotificationStrings();
        expect(scheduled.title, masked.budgetAlertTitle());
        expect(scheduled.body, masked.lockedBody());
        // The payload is untouched: tap → unlock → deep-link still works.
        expect(scheduled.payload.type, NotificationPayloadType.budgetAlert);
        expect(scheduled.payload.id, 'budget-1');
      },
    );

    test('uses the real strings when the lock is disabled', () async {
      await container.read(notificationSchedulerProvider).notifyBudgetAlerts(
        <ThresholdEvent>[event()],
      );

      expect(fake.scheduled, hasLength(1));
      final scheduled = fake.scheduled.single;
      expect(scheduled.title, 'Budget alert');
      expect(scheduled.body, contains('Groceries'));
      expect(scheduled.payload.id, 'budget-1');
    });
  });
}
