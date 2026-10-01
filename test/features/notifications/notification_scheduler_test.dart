import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/budgets.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/recurring_rules.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/money/money.dart';
import 'package:budgetwise/core/money/money_format.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/budgets/data/threshold_alerts.dart';
import 'package:budgetwise/features/budgets/domain/thresholds.dart';
import 'package:budgetwise/features/goals/data/goal_milestone_alerts.dart';
import 'package:budgetwise/features/goals/domain/goal_progress.dart';
import 'package:budgetwise/features/notifications/data/notification_channels.dart';
import 'package:budgetwise/features/notifications/data/notification_payload.dart';
import 'package:budgetwise/features/notifications/data/notification_providers.dart';
import 'package:budgetwise/features/notifications/data/notification_scheduler.dart';
import 'package:budgetwise/features/notifications/data/notification_settings.dart';
import 'package:budgetwise/features/notifications/data/notification_strings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../core/database/test_database.dart';
import 'fake_notifications_service.dart';

/// Controllable [ThresholdAlerts] stand-in for the triggers tests.
///
/// Extends the real notifier so the provider override type-checks; the
/// `build` override skips the budget-view wiring the real one sets up.
class _TestThresholdAlerts extends ThresholdAlerts {
  @override
  List<ThresholdEvent> build() => <ThresholdEvent>[];

  /// Appends [event], firing listeners.
  void push(ThresholdEvent event) {
    state = [...state, event];
  }
}

/// Controllable [GoalMilestoneAlerts] stand-in for the triggers tests.
///
/// Extends the real notifier so the provider override type-checks; the
/// `build` override skips the goal-stream wiring the real one sets up.
class _TestGoalMilestoneAlerts extends GoalMilestoneAlerts {
  @override
  List<GoalMilestoneEvent> build() => <GoalMilestoneEvent>[];

  /// Appends [event], firing listeners.
  void push(GoalMilestoneEvent event) {
    state = [...state, event];
  }
}

/// A goal milestone event for scheduler tests.
GoalMilestoneEvent milestoneEvent(
  String goalId,
  String goalName,
  int milestoneBps,
) => GoalMilestoneEvent(
  goalId: goalId,
  goalName: goalName,
  milestoneBps: milestoneBps,
);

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

  ProviderContainer createContainer({
    List<Override> extraOverrides = const [],
  }) {
    return ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        notificationsServiceProvider.overrideWithValue(fake),
        ...extraOverrides,
      ],
    );
  }

  setUp(() async {
    // Reset the tz local location: `ensureLocalTimeZone()` runs once per
    // process and earlier tests may leave `tz.local` on UTC after its
    // `initializeTimeZones()` reset.
    tz.setLocalLocation(manila);
    db = openTestDatabase();
    fake = FakeNotificationsService();
    container = createContainer();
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

  tz.TZDateTime at(int year, int month, int day, int hour, int minute) =>
      tz.TZDateTime(manila, year, month, day, hour, minute);

  Future<String> createRule({
    String? name = 'Rent',
    RecurrenceFrequency frequency = RecurrenceFrequency.monthly,
    DateTime? startDate,
    DateTime? endDate,
    RecurringMode mode = RecurringMode.autoPost,
    int amountMinor = 50000,
  }) {
    return db.recurringRulesDao.createRule(
      name: name,
      type: TransactionType.expense,
      amountMinor: amountMinor,
      currencyCode: 'PHP',
      accountId: accountId,
      categoryId: categoryId,
      frequency: frequency,
      startDate: startDate ?? DateTime(2026, 9, 5),
      endDate: endDate,
      mode: mode,
    );
  }

  String money(int minor) =>
      formatMoney(Money(minorUnits: minor, currencyCode: 'PHP'));

  ThresholdEvent thresholdEvent(String id, String? name, int bps) =>
      ThresholdEvent(
        budgetId: id,
        budgetName: name,
        thresholdBps: bps,
        percentUsedBps: bps + 100,
        periodStart: DateTime(2026, 10),
      );

  group('billReminderFireTime', () {
    test('fires daysBefore the due date at the reminder time', () {
      expect(
        billReminderFireTime(
          dueDate: DateTime(2026, 10, 5),
          daysBefore: 1,
          reminderMinutes: 540,
          location: manila,
        ),
        at(2026, 10, 4, 9, 0),
      );
    });

    test('same-day reminder when daysBefore is 0', () {
      expect(
        billReminderFireTime(
          dueDate: DateTime(2026, 10, 5),
          daysBefore: 0,
          reminderMinutes: 540,
          location: manila,
        ),
        at(2026, 10, 5, 9, 0),
      );
    });

    test('rolls across month boundaries', () {
      expect(
        billReminderFireTime(
          dueDate: DateTime(2026, 11),
          daysBefore: 2,
          reminderMinutes: 540,
          location: manila,
        ),
        at(2026, 10, 30, 9, 0),
      );
    });
  });

  group('nextDigestFireTime', () {
    test('daily fires at the next time slot today', () {
      expect(
        nextDigestFireTime(
          now: DateTime(2026, 10, 1, 7, 30),
          frequency: DigestFrequency.daily,
          timeMinutes: 480,
          anchor: null,
          location: manila,
        ),
        at(2026, 10, 1, 8, 0),
      );
    });

    test('daily rolls to tomorrow when the time passed', () {
      expect(
        nextDigestFireTime(
          now: DateTime(2026, 10, 1, 9),
          frequency: DigestFrequency.daily,
          timeMinutes: 480,
          anchor: null,
          location: manila,
        ),
        at(2026, 10, 2, 8, 0),
      );
    });

    test('weekly rolls seven days from the anchor', () {
      expect(
        nextDigestFireTime(
          now: DateTime(2026, 10, 1, 9),
          frequency: DigestFrequency.weekly,
          timeMinutes: 480,
          anchor: DateTime(2026, 10, 1, 8),
          location: manila,
        ),
        at(2026, 10, 8, 8, 0),
      );
    });

    test('weekly with a changed time normalizes to the current time', () {
      // The anchor fired at 08:00; the user moved the digest to 18:00 —
      // the next fire keeps the weekday but uses the new time.
      expect(
        nextDigestFireTime(
          now: DateTime(2026, 10, 1, 9),
          frequency: DigestFrequency.weekly,
          timeMinutes: 18 * 60,
          anchor: DateTime(2026, 10, 1, 8),
          location: manila,
        ),
        at(2026, 10, 8, 18, 0),
      );
    });

    test('weekly with a stale anchor falls back to the next daily slot', () {
      // Two weeks without a fire: no catch-up spam, just the next slot.
      expect(
        nextDigestFireTime(
          now: DateTime(2026, 10, 15, 9),
          frequency: DigestFrequency.weekly,
          timeMinutes: 480,
          anchor: DateTime(2026, 10, 1, 8),
          location: manila,
        ),
        at(2026, 10, 16, 8, 0),
      );
    });

    test('weekly without an anchor falls back to the next daily slot', () {
      expect(
        nextDigestFireTime(
          now: DateTime(2026, 10, 1, 7, 30),
          frequency: DigestFrequency.weekly,
          timeMinutes: 480,
          anchor: null,
          location: manila,
        ),
        at(2026, 10, 1, 8, 0),
      );
    });
  });

  group('scheduleBillReminders', () {
    test(
      'schedules one reminder per active rule before the due date',
      () async {
        final ruleId = await createRule();

        await scheduler.scheduleBillReminders(
          now: DateTime(2026, 10, 1, 7, 30),
        );

        expect(fake.scheduled, hasLength(1));
        final scheduled = fake.scheduled.single;
        expect(scheduled.id, NotificationIds.billReminderBase);
        expect(scheduled.title, 'Rent');
        expect(scheduled.body, '${money(50000)} due in 4 days');
        expect(scheduled.scheduledAt, at(2026, 10, 4, 9, 0));
        expect(scheduled.payload.type, NotificationPayloadType.billReminder);
        expect(scheduled.payload.id, ruleId);
        expect(scheduled.channel, NotificationChannelId.billReminders);
      },
    );

    test('rolls forward when the reminder time already passed', () async {
      await container
          .read(notificationSettingsProvider)
          .setBillReminderDaysBefore(0);
      await createRule(
        frequency: RecurrenceFrequency.daily,
        startDate: DateTime(2026, 9, 28),
      );

      // 10:00 on Oct 1: the same-day 09:00 reminder already passed, so the
      // next remindable occurrence is Oct 2.
      await scheduler.scheduleBillReminders(now: DateTime(2026, 10, 1, 10));

      expect(fake.scheduled, hasLength(1));
      final scheduled = fake.scheduled.single;
      expect(scheduled.scheduledAt, at(2026, 10, 2, 9, 0));
      expect(scheduled.body, '${money(50000)} due tomorrow');
    });

    test('skips occurrences already posted', () async {
      final ruleId = await createRule();
      await db.transactionsDao.insertRecurringOccurrence(
        type: TransactionType.expense,
        amountMinor: 50000,
        currencyCode: 'PHP',
        accountId: accountId,
        dueDate: DateTime(2026, 10, 5),
        recurringRuleId: ruleId,
      );

      await scheduler.scheduleBillReminders(now: DateTime(2026, 10, 1, 7, 30));

      expect(fake.scheduled, hasLength(1));
      // The Oct 5 occurrence is settled; the reminder targets Nov 5.
      expect(fake.scheduled.single.scheduledAt, at(2026, 11, 4, 9, 0));
      expect(fake.scheduled.single.body, '${money(50000)} due in 35 days');
    });

    test('skips permanently skipped occurrences', () async {
      final ruleId = await createRule();
      await db.recurringRulesDao.skipOccurrence(
        ruleId: ruleId,
        dueDate: DateTime(2026, 10, 5),
      );

      await scheduler.scheduleBillReminders(now: DateTime(2026, 10, 1, 7, 30));

      expect(fake.scheduled, hasLength(1));
      expect(fake.scheduled.single.scheduledAt, at(2026, 11, 4, 9, 0));
    });

    test('ended schedules get no reminder', () async {
      await createRule(
        frequency: RecurrenceFrequency.daily,
        startDate: DateTime(2026, 9),
        endDate: DateTime(2026, 9, 10),
      );

      await scheduler.scheduleBillReminders(now: DateTime(2026, 10, 1, 7, 30));

      expect(fake.scheduled, isEmpty);
    });

    test('schedules nothing when the master switch is off', () async {
      await createRule();
      await container
          .read(notificationSettingsProvider)
          .setEnabled(enabled: false);

      await scheduler.scheduleBillReminders(now: DateTime(2026, 10, 1, 7, 30));

      expect(fake.scheduled, isEmpty);
    });

    test('schedules nothing when the bill-reminder type is off', () async {
      await createRule();
      await container
          .read(notificationSettingsProvider)
          .setTypeEnabled(NotificationChannelId.billReminders, enabled: false);

      await scheduler.scheduleBillReminders(now: DateTime(2026, 10, 1, 7, 30));

      expect(fake.scheduled, isEmpty);
    });
  });

  group('scheduleDigest', () {
    test('schedules the next digest and persists the anchor', () async {
      await scheduler.scheduleDigest(now: DateTime(2026, 10, 1, 7, 30));

      expect(fake.scheduled, hasLength(1));
      final scheduled = fake.scheduled.single;
      expect(scheduled.id, NotificationIds.digest);
      expect(scheduled.title, 'Daily digest');
      expect(scheduled.scheduledAt, at(2026, 10, 1, 8, 0));
      expect(scheduled.payload.type, NotificationPayloadType.digest);
      expect(scheduled.payload.id, '2026-10-01');
      expect(scheduled.channel, NotificationChannelId.digest);

      final anchor = await container
          .read(notificationSettingsProvider)
          .digestAnchor();
      expect(
        anchor!.millisecondsSinceEpoch,
        at(2026, 10, 1, 8, 0).millisecondsSinceEpoch,
      );
    });

    test('weekly digest rolls seven days from the stored anchor', () async {
      await container
          .read(notificationSettingsProvider)
          .setDigestFrequency(DigestFrequency.weekly);

      await scheduler.scheduleDigest(now: DateTime(2026, 10, 1, 7, 30));
      expect(fake.scheduled.single.scheduledAt, at(2026, 10, 1, 8, 0));

      await scheduler.scheduleDigest(now: DateTime(2026, 10, 1, 9));
      expect(fake.scheduled.single.scheduledAt, at(2026, 10, 8, 8, 0));
      expect(fake.scheduled.single.title, 'Weekly digest');
    });

    test(
      'digest body reports yesterday spend and the at-risk budget',
      () async {
        // Dates derive from the real today so the test is robust whenever
        // it runs: the budget period always contains today, and the spend
        // expectation accounts for a month boundary.
        final today = dateOnly(DateTime.now());
        final yesterday = today.subtract(const Duration(days: 1));
        DateTime atNoon(DateTime day) =>
            DateTime(day.year, day.month, day.day, 12);
        await db.transactionsDao.createTransaction(
          type: TransactionType.expense,
          amountMinor: 1234,
          currencyCode: 'PHP',
          accountId: accountId,
          categoryId: categoryId,
          occurredAt: atNoon(yesterday),
        );
        await db.transactionsDao.createTransaction(
          type: TransactionType.expense,
          amountMinor: 2000,
          currencyCode: 'PHP',
          accountId: accountId,
          categoryId: categoryId,
          occurredAt: DateTime(today.year, today.month, today.day, 6),
        );
        await db.budgetsDao.createBudget(
          scope: BudgetScope.overall,
          amountMinor: 10000,
          currencyCode: 'PHP',
          periodType: BudgetPeriodType.monthly,
          anchorStartDate: today,
          name: 'Test Budget',
          monthStartDay: 1,
        );

        await scheduler.scheduleDigest(
          now: DateTime(today.year, today.month, today.day, 7, 30),
        );

        final periodStart = DateTime(today.year, today.month);
        final spentInPeriod =
            2000 + (yesterday.isBefore(periodStart) ? 0 : 1234);
        expect(
          fake.scheduled.single.body,
          'Yesterday you spent ${money(1234)}; '
          'Test Budget: ${money(10000 - spentInPeriod)} remaining',
        );
      },
    );

    test('digest body without budgets reports spend only', () async {
      final today = dateOnly(DateTime.now());
      final yesterday = today.subtract(const Duration(days: 1));
      await db.transactionsDao.createTransaction(
        type: TransactionType.expense,
        amountMinor: 1234,
        currencyCode: 'PHP',
        accountId: accountId,
        categoryId: categoryId,
        occurredAt: DateTime(yesterday.year, yesterday.month, yesterday.day),
      );

      await scheduler.scheduleDigest(
        now: DateTime(today.year, today.month, today.day, 7, 30),
      );

      expect(fake.scheduled.single.body, 'Yesterday you spent ${money(1234)}');
    });

    test('digest body reports no spending when yesterday was empty', () async {
      final today = dateOnly(DateTime.now());

      await scheduler.scheduleDigest(
        now: DateTime(today.year, today.month, today.day, 7, 30),
      );

      expect(fake.scheduled.single.body, 'No spending yesterday');
    });
  });

  group('notifyBudgetAlerts', () {
    test('fires one notification per event immediately', () async {
      await scheduler.notifyBudgetAlerts([
        thresholdEvent('b1', 'Groceries', 8000),
        thresholdEvent('b2', null, 10000),
      ], now: DateTime(2026, 10, 1, 12));

      expect(fake.scheduled, hasLength(2));
      expect(fake.scheduled[0].id, NotificationIds.budgetAlertBase);
      expect(fake.scheduled[0].title, 'Budget alert');
      expect(fake.scheduled[0].body, "Budget 'Groceries' reached 80%");
      expect(fake.scheduled[0].scheduledAt, at(2026, 10, 1, 12, 0));
      expect(
        fake.scheduled[0].payload.type,
        NotificationPayloadType.budgetAlert,
      );
      expect(fake.scheduled[0].payload.id, 'b1');
      expect(fake.scheduled[0].channel, NotificationChannelId.budgetAlerts);
      expect(fake.scheduled[1].id, NotificationIds.budgetAlertBase + 1);
      expect(fake.scheduled[1].body, "Budget 'Untitled budget' reached 100%");
    });

    test('shifts the fire time out of quiet hours', () async {
      final settings = container.read(notificationSettingsProvider);
      await settings.setQuietHoursEnabled(enabled: true);
      await settings.setQuietHours(startMinutes: 22 * 60, endMinutes: 7 * 60);

      await scheduler.notifyBudgetAlerts([
        thresholdEvent('b1', 'Groceries', 8000),
      ], now: DateTime(2026, 10, 1, 23, 30));

      // 23:30 is inside quiet hours → shifted to the next 07:00, through
      // the real policy.
      expect(fake.scheduled.single.scheduledAt, at(2026, 10, 2, 7, 0));
    });

    test('schedules nothing when budget alerts are disabled', () async {
      await container
          .read(notificationSettingsProvider)
          .setTypeEnabled(NotificationChannelId.budgetAlerts, enabled: false);

      await scheduler.notifyBudgetAlerts([
        thresholdEvent('b1', 'Groceries', 8000),
      ]);

      expect(fake.scheduled, isEmpty);
    });

    test('empty batch schedules nothing', () async {
      await scheduler.notifyBudgetAlerts(const []);

      expect(fake.scheduled, isEmpty);
    });
  });

  group('notifyRecurringPosted', () {
    test('fires one grouped notice per batch', () async {
      await scheduler.notifyRecurringPosted(
        count: 3,
        date: DateTime(2026, 10),
        now: DateTime(2026, 10, 1, 8, 5),
      );

      expect(fake.scheduled, hasLength(1));
      final scheduled = fake.scheduled.single;
      expect(scheduled.id, NotificationIds.recurringPostedBatch);
      expect(scheduled.title, 'Recurring transactions posted');
      expect(scheduled.body, '3 recurring transactions were posted');
      expect(scheduled.scheduledAt, at(2026, 10, 1, 8, 5));
      expect(scheduled.payload.type, NotificationPayloadType.recurringPosted);
      expect(scheduled.payload.id, '2026-10-01');
      expect(scheduled.channel, NotificationChannelId.recurringPosted);
    });

    test('singular wording for a single posting', () async {
      await scheduler.notifyRecurringPosted(
        count: 1,
        date: DateTime(2026, 10),
        now: DateTime(2026, 10, 1, 8, 5),
      );

      expect(fake.scheduled.single.body, '1 recurring transaction was posted');
    });

    test('zero count schedules nothing', () async {
      await scheduler.notifyRecurringPosted(count: 0, date: DateTime(2026, 10));

      expect(fake.scheduled, isEmpty);
    });
  });

  group('syncAskFirstSummary', () {
    final now = DateTime(2026, 10, 1, 7, 30);

    test('fires once per pending set and dedupes repeats', () async {
      final ruleId = await createRule(
        name: 'Netflix',
        mode: RecurringMode.askFirst,
        startDate: DateTime(2026, 9),
      );

      await scheduler.syncAskFirstSummary(now: now);

      expect(fake.scheduled, hasLength(1));
      final scheduled = fake.scheduled.single;
      expect(scheduled.id, NotificationIds.askFirstSummary);
      expect(scheduled.title, 'Confirm recurring transactions');
      expect(scheduled.body, '2 transactions need your confirmation');
      expect(scheduled.payload.type, NotificationPayloadType.recurringPosted);
      // Oldest pending first: the payload deep-links to its rule.
      expect(scheduled.payload.id, ruleId);

      // Same set again → no duplicate notification.
      await scheduler.syncAskFirstSummary(now: now);
      expect(fake.scheduled, hasLength(1));

      final shown = await container
          .read(notificationSettingsProvider)
          .askFirstSummaryShownFor();
      expect(shown, hasLength(2));
    });

    test('re-fires when the pending set changes', () async {
      await createRule(
        name: 'Netflix',
        mode: RecurringMode.askFirst,
        startDate: DateTime(2026, 9),
      );
      await scheduler.syncAskFirstSummary(now: now);
      expect(
        fake.scheduled.single.body,
        '2 transactions need your confirmation',
      );

      await createRule(
        name: 'Gym',
        mode: RecurringMode.askFirst,
        startDate: DateTime(2026, 9, 15),
      );
      await scheduler.syncAskFirstSummary(now: now);

      // Still a single summary (same id replaces), with the new count.
      expect(fake.scheduled, hasLength(1));
      expect(
        fake.scheduled.single.body,
        '3 transactions need your confirmation',
      );
    });

    test('cancels the summary when nothing is pending', () async {
      final ruleId = await createRule(
        mode: RecurringMode.askFirst,
        startDate: DateTime(2026, 9),
      );
      await scheduler.syncAskFirstSummary(now: now);
      expect(fake.scheduled, hasLength(1));

      await db.recurringRulesDao.skipOccurrence(
        ruleId: ruleId,
        dueDate: DateTime(2026, 9),
      );
      await db.recurringRulesDao.skipOccurrence(
        ruleId: ruleId,
        dueDate: DateTime(2026, 10),
      );
      await scheduler.syncAskFirstSummary(now: now);

      expect(fake.scheduled, isEmpty);
      final shown = await container
          .read(notificationSettingsProvider)
          .askFirstSummaryShownFor();
      expect(shown, isEmpty);
    });

    test('schedules nothing when the master switch is off', () async {
      await createRule(
        mode: RecurringMode.askFirst,
        startDate: DateTime(2026, 9),
      );
      await container
          .read(notificationSettingsProvider)
          .setEnabled(enabled: false);

      await scheduler.syncAskFirstSummary(now: now);

      expect(fake.scheduled, isEmpty);
    });
  });

  group('rescheduleAll', () {
    Future<void> seedStaleSchedule() {
      return fake.scheduleNotification(
        id: 9999,
        title: 'stale',
        body: 'stale',
        scheduledAt: at(2026, 10, 2, 9, 0),
        payload: const NotificationPayload(
          type: NotificationPayloadType.billReminder,
          id: 'stale',
        ),
        channel: NotificationChannelId.billReminders,
      );
    }

    test('cancels stale schedules and re-derives everything', () async {
      await createRule();
      await seedStaleSchedule();

      await scheduler.rescheduleAll(now: DateTime(2026, 10, 1, 7, 30));

      final ids = fake.scheduled.map((s) => s.id).toSet();
      expect(ids, contains(NotificationIds.billReminderBase));
      expect(ids, contains(NotificationIds.digest));
      expect(ids, isNot(contains(9999)));
      // No ask-first rules → no summary.
      expect(ids, isNot(contains(NotificationIds.askFirstSummary)));
    });

    test('master off cancels everything and schedules nothing', () async {
      await createRule();
      await seedStaleSchedule();
      await container
          .read(notificationSettingsProvider)
          .setEnabled(enabled: false);

      await scheduler.rescheduleAll(now: DateTime(2026, 10, 1, 7, 30));

      expect(fake.scheduled, isEmpty);
    });
  });

  group('notifyGoalMilestones', () {
    test('fires one notification per event immediately', () async {
      await scheduler.notifyGoalMilestones([
        milestoneEvent('g1', 'Emergency fund', 5000),
        milestoneEvent('g2', 'Trip', 10000),
      ], now: DateTime(2026, 10, 1, 12));

      final scheduled = fake.scheduled
          .where((s) => s.channel == NotificationChannelId.goalMilestones)
          .toList();
      expect(scheduled, hasLength(2));
      expect(scheduled[0].id, NotificationIds.goalMilestoneBase);
      expect(scheduled[1].id, NotificationIds.goalMilestoneBase + 1);
      expect(scheduled[0].title, 'Savings goal milestone');
      expect(scheduled[0].body, "Goal 'Emergency fund' reached 50%");
      expect(scheduled[1].body, "Goal 'Trip' reached 100%");
      // Milestones are immediate: no quiet-hours or future scheduling.
      expect(scheduled[0].scheduledAt, at(2026, 10, 1, 12, 0));
      expect(
        scheduled[0].payload,
        const NotificationPayload(
          type: NotificationPayloadType.goalMilestone,
          id: 'g1',
        ),
      );
    });

    test('rounds the milestone percentage to a whole number', () async {
      await scheduler.notifyGoalMilestones([
        milestoneEvent('g1', 'Fund', 2500),
      ], now: DateTime(2026, 10, 1, 12));

      expect(fake.scheduled.single.body, "Goal 'Fund' reached 25%");
    });

    test('shifts the fire time out of quiet hours', () async {
      final settings = container.read(notificationSettingsProvider);
      await settings.setQuietHoursEnabled(enabled: true);
      await settings.setQuietHours(startMinutes: 22 * 60, endMinutes: 7 * 60);

      await scheduler.notifyGoalMilestones([
        milestoneEvent('g1', 'Fund', 5000),
      ], now: DateTime(2026, 10, 1, 23, 30));

      // 23:30 is inside quiet hours → shifted to 07:00 next day.
      expect(fake.scheduled.single.scheduledAt, at(2026, 10, 2, 7, 0));
    });

    test('schedules nothing when goal milestones are disabled', () async {
      await container
          .read(notificationSettingsProvider)
          .setTypeEnabled(NotificationChannelId.goalMilestones, enabled: false);

      await scheduler.notifyGoalMilestones([
        milestoneEvent('g1', 'Fund', 5000),
      ], now: DateTime(2026, 10, 1, 12));

      expect(fake.scheduled, isEmpty);
    });

    test('an empty batch schedules nothing', () async {
      await scheduler.notifyGoalMilestones(
        const [],
        now: DateTime(2026, 10, 1, 12),
      );

      expect(fake.scheduled, isEmpty);
    });
  });

  group('notificationTriggersProvider', () {
    void rebuildContainer({List<Override> extraOverrides = const []}) {
      container.dispose();
      container = createContainer(extraOverrides: extraOverrides);
      scheduler = container.read(notificationSchedulerProvider);
    }

    test('threshold events fire budget alerts', () async {
      rebuildContainer(
        extraOverrides: [
          thresholdAlertsProvider.overrideWith(_TestThresholdAlerts.new),
        ],
      );
      container.read(notificationTriggersProvider);
      (container.read(thresholdAlertsProvider.notifier) as _TestThresholdAlerts)
          .push(thresholdEvent('b1', 'Groceries', 8000));
      // The trigger listener schedules fire-and-forget; flush it.
      await Future<void>.delayed(const Duration(milliseconds: 300));

      final scheduled = fake.scheduled
          .where((s) => s.channel == NotificationChannelId.budgetAlerts)
          .toList();
      expect(scheduled, hasLength(1));
      expect(scheduled.single.body, "Budget 'Groceries' reached 80%");
    });

    test('milestone events fire goal milestone notifications', () async {
      rebuildContainer(
        extraOverrides: [
          goalMilestoneAlertsProvider.overrideWith(
            _TestGoalMilestoneAlerts.new,
          ),
        ],
      );
      container.read(notificationTriggersProvider);
      (container.read(goalMilestoneAlertsProvider.notifier)
              as _TestGoalMilestoneAlerts)
          .push(milestoneEvent('g1', 'Emergency fund', 2500));
      // The trigger listener schedules fire-and-forget; flush it.
      await Future<void>.delayed(const Duration(milliseconds: 300));

      final scheduled = fake.scheduled
          .where((s) => s.channel == NotificationChannelId.goalMilestones)
          .toList();
      expect(scheduled, hasLength(1));
      expect(scheduled.single.body, "Goal 'Emergency fund' reached 25%");
    });

    test('settings changes re-derive the schedules', () async {
      rebuildContainer();
      container.read(notificationTriggersProvider);
      await scheduler.scheduleDigest(now: DateTime(2026, 10, 1, 7, 30));
      expect(fake.scheduled.single.scheduledAt, at(2026, 10, 1, 8, 0));

      await container.read(notificationSettingsProvider).setDigestTime(18 * 60);
      // The digest-time change re-runs rescheduleAll fire-and-forget.
      await Future<void>.delayed(const Duration(milliseconds: 300));

      final digests = fake.scheduled
          .where((s) => s.id == NotificationIds.digest)
          .toList();
      expect(digests, hasLength(1));
      // The re-derived digest fires at the new time of day, in the
      // future (rescheduleAll uses the real clock here).
      expect(digests.single.scheduledAt.hour, 18);
      expect(digests.single.scheduledAt.minute, 0);
      expect(
        digests.single.scheduledAt.isAfter(tz.TZDateTime.now(manila)),
        isTrue,
      );
    });
  });

  group('notification settings additions', () {
    NotificationSettings settings() =>
        container.read(notificationSettingsProvider);

    test('bill reminder days default to 1 and round-trip', () async {
      expect(await settings().billReminderDaysBefore(), 1);
      await settings().setBillReminderDaysBefore(3);
      expect(await settings().billReminderDaysBefore(), 3);
      expect(() => settings().setBillReminderDaysBefore(31), throwsRangeError);
    });

    test('bill reminder time defaults to 09:00 and round-trips', () async {
      expect(await settings().billReminderTime(), 9 * 60);
      await settings().setBillReminderTime(7 * 60 + 30);
      expect(await settings().billReminderTime(), 7 * 60 + 30);
    });

    test('digest frequency defaults to daily and round-trips', () async {
      expect(await settings().digestFrequency(), DigestFrequency.daily);
      await settings().setDigestFrequency(DigestFrequency.weekly);
      expect(await settings().digestFrequency(), DigestFrequency.weekly);
    });

    test('digest anchor round-trips', () async {
      expect(await settings().digestAnchor(), isNull);
      final fireAt = at(2026, 10, 1, 8, 0);
      await settings().setDigestAnchor(fireAt);
      expect(
        (await settings().digestAnchor())!.millisecondsSinceEpoch,
        fireAt.millisecondsSinceEpoch,
      );
    });

    test('ask-first shown-set round-trips', () async {
      expect(await settings().askFirstSummaryShownFor(), isEmpty);
      await settings().setAskFirstSummaryShownFor(['r1|2026-10-01']);
      expect(await settings().askFirstSummaryShownFor(), ['r1|2026-10-01']);
    });

    test('goal milestone toggle defaults to on and round-trips', () async {
      const channel = NotificationChannelId.goalMilestones;
      expect(await settings().isTypeEnabled(channel), isTrue);
      await settings().setTypeEnabled(channel, enabled: false);
      expect(await settings().isTypeEnabled(channel), isFalse);
      await settings().setTypeEnabled(channel, enabled: true);
      expect(await settings().isTypeEnabled(channel), isTrue);
    });

    test('fired goal milestones round-trip and merge per goal', () async {
      expect(await settings().goalMilestonesFired(), isEmpty);

      await settings().setGoalMilestonesFired({
        'g1': {2500},
      });
      expect(await settings().goalMilestonesFired(), {
        'g1': {2500},
      });

      // Setting a second goal merges without touching the first.
      await settings().setGoalMilestonesFired({
        'g1': {2500, 5000},
        'g2': {2500},
      });
      expect(await settings().goalMilestonesFired(), {
        'g1': {2500, 5000},
        'g2': {2500},
      });

      // Pruning is a plain set-write with the goal omitted.
      await settings().setGoalMilestonesFired({
        'g2': {2500},
      });
      expect(await settings().goalMilestonesFired(), {
        'g2': {2500},
      });
    });

    test('out-of-range persisted values fall back to defaults', () async {
      await db.settingsDao.setValue(
        NotificationSettingKeys.billReminderDaysBefore,
        '99',
      );
      expect(await settings().billReminderDaysBefore(), 1);
    });

    test('a corrupt fired-milestones row falls back to empty', () async {
      await db.settingsDao.setValue(
        NotificationSettingKeys.goalMilestonesFired,
        'not-json{',
      );
      expect(await settings().goalMilestonesFired(), isEmpty);
    });
  });

  group('EnglishNotificationStrings', () {
    const strings = EnglishNotificationStrings();

    test('bill reminder texts', () {
      expect(strings.billReminderTitle('Rent'), 'Rent');
      expect(strings.billReminderTitle(null), 'Bill reminder');
      expect(
        strings.billReminderBody(amount: 'X', daysUntilDue: 0),
        'X due today',
      );
      expect(
        strings.billReminderBody(amount: 'X', daysUntilDue: 1),
        'X due tomorrow',
      );
      expect(
        strings.billReminderBody(amount: 'X', daysUntilDue: 4),
        'X due in 4 days',
      );
    });

    test('budget alert texts', () {
      expect(strings.budgetAlertTitle(), 'Budget alert');
      expect(
        strings.budgetAlertBody(budgetName: 'Groceries', thresholdBps: 8000),
        "Budget 'Groceries' reached 80%",
      );
      expect(
        strings.budgetAlertBody(budgetName: null, thresholdBps: 10000),
        "Budget 'Untitled budget' reached 100%",
      );
    });

    test('basis-point percents round half-up', () {
      expect(
        strings.budgetAlertBody(budgetName: 'G', thresholdBps: 6850),
        "Budget 'G' reached 69%",
      );
      expect(
        strings.budgetAlertBody(budgetName: 'G', thresholdBps: 6849),
        "Budget 'G' reached 68%",
      );
    });

    test('digest texts', () {
      expect(strings.digestTitle(weekly: false), 'Daily digest');
      expect(strings.digestTitle(weekly: true), 'Weekly digest');
      expect(strings.digestSpendPart('X'), 'Yesterday you spent X');
      expect(strings.digestNoSpendPart(), 'No spending yesterday');
      expect(
        strings.digestBudgetRemaining(budgetName: 'G', amount: 'X'),
        'G: X remaining',
      );
      expect(
        strings.digestBudgetOver(budgetName: null, amount: 'X'),
        'Untitled budget: X over budget',
      );
      expect(strings.unnamedBudget(), 'Untitled budget');
    });

    test('goal milestone texts', () {
      expect(strings.goalMilestoneTitle(), 'Savings goal milestone');
      expect(
        strings.goalMilestoneBody(
          goalName: 'Emergency fund',
          milestoneBps: 2500,
        ),
        "Goal 'Emergency fund' reached 25%",
      );
      expect(
        strings.goalMilestoneBody(goalName: 'Trip', milestoneBps: 10000),
        "Goal 'Trip' reached 100%",
      );
    });

    test('posted and ask-first texts pluralize', () {
      expect(strings.recurringPostedTitle(), 'Recurring transactions posted');
      expect(
        strings.recurringPostedBody(1),
        '1 recurring transaction was posted',
      );
      expect(
        strings.recurringPostedBody(3),
        '3 recurring transactions were posted',
      );
      expect(strings.askFirstSummaryTitle(), 'Confirm recurring transactions');
      expect(
        strings.askFirstSummaryBody(1),
        '1 transaction needs your confirmation',
      );
      expect(
        strings.askFirstSummaryBody(2),
        '2 transactions need your confirmation',
      );
    });
  });
}
