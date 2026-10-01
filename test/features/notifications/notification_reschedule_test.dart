import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/recurring_rules.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/features/notifications/data/notification_payload.dart';
import 'package:budgetwise/features/notifications/data/notification_providers.dart';
import 'package:budgetwise/features/notifications/data/notification_scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../core/database/test_database.dart';
import 'fake_notifications_service.dart';

/// Scheduling behavior under a controlled clock, through the real
/// [NotificationScheduler] and [FakeNotificationsService].
///
/// The repo's fake-clock convention is the scheduler's injectable `now`
/// parameter (see `notification_scheduler_test.dart`) — no FakeAsync: the
/// scheduler is async I/O over the database, not timer-driven. The iOS
/// 64-notification window through the scheduler is covered by Task 7's
/// `notification_window_test.dart` ('rolling window in the scheduler');
/// these tests cover the clock-driven behavior Task 7 left open:
/// idempotent reschedule passes, rolling the schedule forward as the
/// clock advances, and deterministic ids when the rule set changes.
void main() {
  late tz.Location manila;

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    initializeTimeZones();
    manila = tz.getLocation('Asia/Manila');
    tz.setLocalLocation(manila);
  });

  late AppDatabase db;
  late ProviderContainer container;
  late FakeNotificationsService fake;
  late NotificationScheduler scheduler;
  late String accountId;
  late String categoryId;

  setUp(() async {
    // Reset the tz local location: `ensureLocalTimeZone()` runs once per
    // process and earlier tests may leave `tz.local` on UTC after its
    // `initializeTimeZones()` reset.
    tz.setLocalLocation(manila);
    db = openTestDatabase();
    fake = FakeNotificationsService();
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        notificationsServiceProvider.overrideWithValue(fake),
      ],
    );
    scheduler = container.read(notificationSchedulerProvider);
    accountId = await db.accountsDao.createAccount(
      name: 'Cash',
      type: AccountType.cash,
      currencyCode: 'PHP',
    );
    categoryId = await db.categoriesDao.createCategory(
      name: 'Bills',
      kind: CategoryKind.expense,
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<String> createDailyRule(DateTime startDate, {String? name}) {
    return db.recurringRulesDao.createRule(
      name: name ?? 'Rule',
      type: TransactionType.expense,
      amountMinor: 50000,
      currencyCode: 'PHP',
      accountId: accountId,
      categoryId: categoryId,
      frequency: RecurrenceFrequency.daily,
      startDate: startDate,
      mode: RecurringMode.autoPost,
    );
  }

  tz.TZDateTime at(int month, int day, int hour, [int minute = 0]) =>
      tz.TZDateTime(manila, 2026, month, day, hour, minute);

  /// The fake's pending set, sorted by notification id.
  List<RecordedSchedule> pendingById() {
    final sorted = fake.scheduled.toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    return sorted;
  }

  group('reschedule with a controlled clock', () {
    test('rescheduling at the same instant is idempotent', () async {
      final ruleId = await createDailyRule(DateTime(2026, 9, 28));
      final now = DateTime(2026, 10, 1, 7, 30);

      await scheduler.rescheduleAll(now: now);
      var pending = pendingById();
      // One bill reminder (id 1000) + the rolling digest (id 1).
      expect(pending.map((s) => s.id), [1, 1000]);
      expect(pending[0].scheduledAt, at(10, 1, 8));
      expect(pending[1].scheduledAt, at(10, 1, 9));
      expect(
        pending[1].payload,
        NotificationPayload(
          type: NotificationPayloadType.billReminder,
          id: ruleId,
        ),
      );

      await scheduler.rescheduleAll(now: now);
      pending = pendingById();
      expect(pending.map((s) => s.id), [1, 1000]);
      expect(pending[0].scheduledAt, at(10, 1, 8));
      expect(pending[1].scheduledAt, at(10, 1, 9));
      expect(
        pending[1].payload,
        NotificationPayload(
          type: NotificationPayloadType.billReminder,
          id: ruleId,
        ),
      );
    });

    test('advancing the clock past a fired reminder rolls the schedule '
        'forward with no stale entries', () async {
      await createDailyRule(DateTime(2026, 9, 28));

      await scheduler.rescheduleAll(now: DateTime(2026, 10, 1, 7, 30));
      var pending = pendingById();
      expect(pending.map((s) => s.id), [1, 1000]);
      // Digest fires today 08:00; the reminder for the Oct 2 due date
      // fires today 09:00 (1 day before, at 09:00).
      expect(pending[0].scheduledAt, at(10, 1, 8));
      expect(pending[1].scheduledAt, at(10, 1, 9));

      // Move the clock past both fire times: the next pass cancels the
      // stale set and re-derives from the new now.
      await scheduler.rescheduleAll(now: DateTime(2026, 10, 1, 10));
      pending = pendingById();
      expect(pending.map((s) => s.id), [1, 1000]);
      // The Oct 2 reminder already fired, so the reminder now targets the
      // Oct 3 due date; the digest rolls to tomorrow 08:00.
      expect(pending[0].scheduledAt, at(10, 2, 8));
      expect(pending[1].scheduledAt, at(10, 2, 9));
    });

    test(
      'a second rule adds its own reminder without disturbing the first',
      () async {
        final firstRuleId = await createDailyRule(
          DateTime(2026, 9, 28),
          name: 'Rent',
        );
        final now = DateTime(2026, 10, 1, 7, 30);
        await scheduler.rescheduleAll(now: now);
        var pending = pendingById();
        expect(pending.map((s) => s.id), [1, 1000]);

        final secondRuleId = await createDailyRule(
          DateTime(2026, 9, 29),
          name: 'Gym',
        );
        await scheduler.rescheduleAll(now: now);
        pending = pendingById();

        // Digest (id 1) and the first rule's reminder (id 1000) are
        // unchanged; the new rule gets the next deterministic id (1001).
        expect(pending.map((s) => s.id), [1, 1000, 1001]);
        expect(pending[0].scheduledAt, at(10, 1, 8));
        expect(pending[1].scheduledAt, at(10, 1, 9));
        expect(
          pending[1].payload,
          NotificationPayload(
            type: NotificationPayloadType.billReminder,
            id: firstRuleId,
          ),
        );
        expect(
          pending[2].payload,
          NotificationPayload(
            type: NotificationPayloadType.billReminder,
            id: secondRuleId,
          ),
        );
        // Both daily rules' next remindable due date is Oct 2 (the Oct 1
        // reminder already fired), so both fire today 09:00.
        expect(pending[2].scheduledAt, at(10, 1, 9));
      },
    );
  });
}
