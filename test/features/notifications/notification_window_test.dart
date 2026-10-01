import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/recurring_rules.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/features/notifications/data/notification_channels.dart';
import 'package:budgetwise/features/notifications/data/notification_payload.dart';
import 'package:budgetwise/features/notifications/data/notification_providers.dart';
import 'package:budgetwise/features/notifications/data/notification_scheduler.dart';
import 'package:budgetwise/features/notifications/data/notification_window.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../core/database/test_database.dart';
import 'fake_notifications_service.dart';

void main() {
  // Eager (not in setUpAll): the `at` helper below runs while the groups
  // are being registered, before any setUpAll callback.
  TestWidgetsFlutterBinding.ensureInitialized();
  initializeTimeZones();
  final manila = tz.getLocation('Asia/Manila');
  tz.setLocalLocation(manila);

  ScheduledNotification spec(String key, int id, tz.TZDateTime fireAt) =>
      ScheduledNotification(
        windowKey: key,
        fireAt: fireAt,
        id: id,
        title: 'title',
        body: 'body',
        payload: const NotificationPayload(
          type: NotificationPayloadType.billReminder,
          id: 'x',
        ),
        channel: NotificationChannelId.billReminders,
      );

  tz.TZDateTime at(int year, int month, int day, int hour, int minute) =>
      tz.TZDateTime(manila, year, month, day, hour, minute);

  group('selectScheduledWindow', () {
    // The fake clock: all fire times below derive from this instant.
    final now = at(2026, 10, 1, 7, 30);

    List<ScheduledNotification> specsFrom(
      tz.TZDateTime base,
      int count, {
      int hour = 9,
    }) => [
      for (var i = 0; i < count; i++)
        spec(
          'k$i',
          1000 + i,
          // Calendar day stepping via DateTime normalization (day
          // overflow rolls into the next month).
          () {
            final day = DateTime(base.year, base.month, base.day + i);
            return tz.TZDateTime(manila, day.year, day.month, day.day, hour);
          }(),
        ),
    ];

    test('keeps the N most imminent, sorted by fire time', () {
      final input = specsFrom(now, 5).reversed.toList();

      final selected = selectScheduledWindow(input, limit: 3);

      expect([for (final s in selected) s.windowKey], ['k0', 'k1', 'k2']);
      expect([for (final s in selected) s.id], [1000, 1001, 1002]);
    });

    test('null limit keeps everything, sorted', () {
      final input = specsFrom(now, 5).reversed.toList();

      final selected = selectScheduledWindow(input);

      expect(selected, hasLength(5));
      expect(
        [for (final s in selected) s.windowKey],
        ['k0', 'k1', 'k2', 'k3', 'k4'],
      );
    });

    test('limit at or above the count keeps everything', () {
      final input = specsFrom(now, 3);

      expect(selectScheduledWindow(input, limit: 3), hasLength(3));
      expect(selectScheduledWindow(input, limit: 100), hasLength(3));
    });

    test('limit zero keeps nothing', () {
      expect(selectScheduledWindow(specsFrom(now, 3), limit: 0), isEmpty);
    });

    test('empty input returns empty', () {
      expect(
        selectScheduledWindow(const [], limit: iosScheduledNotificationLimit),
        isEmpty,
      );
    });

    test('ties break by window key for a deterministic order', () {
      final fireAt = at(2026, 10, 2, 9, 0);
      final input = [spec('b', 1001, fireAt), spec('a', 1000, fireAt)];

      final selected = selectScheduledWindow(input, limit: 1);

      expect(selected.single.windowKey, 'a');
      expect(selected.single.id, 1000);
    });

    test('compares instants, not wall clocks', () {
      // 09:00 Manila (+08:00) is the same instant as 01:00 UTC — a tie,
      // resolved by window key.
      final manilaNine = at(2026, 10, 2, 9, 0);
      final utcOne = tz.TZDateTime(tz.getLocation('UTC'), 2026, 10, 2, 1);
      expect(manilaNine.compareTo(utcOne), 0);

      final selected = selectScheduledWindow([
        spec('b', 1001, manilaNine),
        spec('a', 1000, utcOne),
      ], limit: 1);

      expect(selected.single.windowKey, 'a');
    });

    test('does not mutate the input list', () {
      final input = specsFrom(now, 5).reversed.toList();
      final before = input.toList();

      selectScheduledWindow(input, limit: 2);

      expect(input, before);
    });

    test('identical passes select identically (stable ids)', () {
      final input = specsFrom(now, 100);

      final first = selectScheduledWindow(
        input,
        limit: iosScheduledNotificationLimit,
      );
      final second = selectScheduledWindow(
        input,
        limit: iosScheduledNotificationLimit,
      );

      expect([for (final s in second) s.id], [for (final s in first) s.id]);
      expect(
        [for (final s in second) s.fireAt],
        [for (final s in first) s.fireAt],
      );
    });
  });

  group('scheduledWindowLimitFor', () {
    test('iOS caps at 64', () {
      expect(iosScheduledNotificationLimit, 64);
      expect(
        scheduledWindowLimitFor(TargetPlatform.iOS),
        iosScheduledNotificationLimit,
      );
    });

    test('other platforms are uncapped', () {
      expect(scheduledWindowLimitFor(TargetPlatform.android), isNull);
      expect(scheduledWindowLimitFor(TargetPlatform.fuchsia), isNull);
      expect(scheduledWindowLimitFor(TargetPlatform.linux), isNull);
      expect(scheduledWindowLimitFor(TargetPlatform.macOS), isNull);
      expect(scheduledWindowLimitFor(TargetPlatform.windows), isNull);
    });
  });

  group('rolling window in the scheduler', () {
    late AppDatabase db;
    late ProviderContainer container;
    late FakeNotificationsService fake;
    late NotificationScheduler scheduler;
    late String accountId;
    late String categoryId;

    // The fake clock shared by these tests.
    final now = DateTime(2026, 10, 1, 7, 30);

    setUp(() async {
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
      debugDefaultTargetPlatformOverride = null;
    });

    tearDown(() async {
      debugDefaultTargetPlatformOverride = null;
      container.dispose();
      await db.close();
    });

    /// Monthly rules with strictly increasing start dates, so rule i is
    /// due on the i-th monthly anniversary of 2026-10-02 and its reminder
    /// fires a day earlier at 09:00 — 70 distinct, increasing fire times.
    Future<void> createMonthlyRules(int count) async {
      for (var i = 0; i < count; i++) {
        await db.recurringRulesDao.createRule(
          type: TransactionType.expense,
          amountMinor: 50000,
          currencyCode: 'PHP',
          accountId: accountId,
          categoryId: categoryId,
          frequency: RecurrenceFrequency.monthly,
          startDate: DateTime(2026, 10, 2).add(Duration(days: 31 * i)),
          mode: RecurringMode.autoPost,
        );
      }
    }

    test('iOS keeps only the 64 most imminent of 71 candidates', () async {
      await createMonthlyRules(70);
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await scheduler.scheduleBillReminders(now: now);
      final allReminderFires = [for (final s in fake.scheduled) s.scheduledAt]
        ..sort();
      expect(allReminderFires, hasLength(70));

      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await scheduler.rescheduleAll(now: now);

      // 70 reminders + the digest = 71 candidates → 64 scheduled.
      expect(fake.scheduled, hasLength(64));
      final ids = fake.scheduled.map((s) => s.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
      final keptFires = [for (final s in fake.scheduled) s.scheduledAt]..sort();
      // The digest (08:00) is the single most imminent candidate and
      // keeps its fixed id.
      expect(keptFires.first, at(2026, 10, 1, 8, 0));
      expect(
        fake.scheduled
            .firstWhere((s) => s.id == NotificationIds.digest)
            .scheduledAt,
        at(2026, 10, 1, 8, 0),
      );
      // The 63 kept reminders are the earliest reminder fire times; the
      // 7 latest reminders (rules 63–69) are trimmed.
      expect(keptFires.skip(1).toList(), allReminderFires.take(63).toList());
      expect(ids.toSet(), {
        NotificationIds.digest,
        for (var i = 0; i < 63; i++) 1000 + i,
      });
    });

    test('iOS re-runs with unchanged state yield identical ids', () async {
      await createMonthlyRules(70);
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;

      await scheduler.rescheduleAll(now: now);
      final first = {for (final s in fake.scheduled) s.id: s.scheduledAt};

      await scheduler.rescheduleAll(now: now);
      final second = {for (final s in fake.scheduled) s.id: s.scheduledAt};

      expect(second, first);
    });

    test('android schedules everything (behavior unchanged)', () async {
      await createMonthlyRules(70);
      debugDefaultTargetPlatformOverride = TargetPlatform.android;

      await scheduler.rescheduleAll(now: now);

      // 70 reminders + the digest, no trimming.
      expect(fake.scheduled, hasLength(71));
      final ids = fake.scheduled.map((s) => s.id).toSet();
      expect(ids, {
        NotificationIds.digest,
        for (var i = 0; i < 70; i++) 1000 + i,
      });
    });
  });
}
