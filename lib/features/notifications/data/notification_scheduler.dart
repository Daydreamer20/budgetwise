import 'dart:async';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/money/money.dart';
import 'package:budgetwise/core/money/money_format.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/backup/data/backup_settings.dart';
import 'package:budgetwise/features/backup/domain/auto_backup_schedule.dart';
import 'package:budgetwise/features/budgets/data/budgets_providers.dart';
import 'package:budgetwise/features/budgets/data/threshold_alerts.dart';
import 'package:budgetwise/features/budgets/domain/thresholds.dart';
import 'package:budgetwise/features/dashboard/data/dashboard_budgets_providers.dart';
import 'package:budgetwise/features/demo/data/demo_mode_state.dart';
import 'package:budgetwise/features/goals/data/goal_milestone_alerts.dart';
import 'package:budgetwise/features/goals/domain/goal_progress.dart';
import 'package:budgetwise/features/notifications/data/notification_channels.dart';
import 'package:budgetwise/features/notifications/data/notification_payload.dart';
import 'package:budgetwise/features/notifications/data/notification_policy.dart';
import 'package:budgetwise/features/notifications/data/notification_providers.dart';
import 'package:budgetwise/features/notifications/data/notification_settings.dart';
import 'package:budgetwise/features/notifications/data/notification_strings.dart';
import 'package:budgetwise/features/notifications/data/notification_timezone.dart';
import 'package:budgetwise/features/notifications/data/notification_window.dart';
import 'package:budgetwise/features/notifications/data/notifications_service.dart';
import 'package:budgetwise/features/recurring/data/recurring_providers.dart';
import 'package:budgetwise/features/recurring/domain/schedule_generator.dart';
import 'package:budgetwise/features/security/data/lock_settings.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

/// Stable notification ids.
///
/// The plugin replaces a pending notification when a new one is scheduled
/// with the same id. Singletons (digest, ask-first summary, posted batch)
/// use fixed ids; [NotificationScheduler.rescheduleAll] cancels everything
/// before re-scheduling, so the per-rule bill reminders use deterministic
/// per-pass ids and budget alerts (fired immediately in batches) are
/// indexed within the batch.
///
/// On iOS only the [iosScheduledNotificationLimit] most imminent specs
/// are scheduled at all (see `notification_window.dart`); the ids below
/// are assigned before that selection, so trimming never renumbers the
/// survivors — a re-run with unchanged state yields identical ids.
class NotificationIds {
  new _();

  /// The rolling digest schedule (exactly one pending at a time).
  static const int digest = 1;

  /// The ask-first "needs confirmation" summary (at most one).
  static const int askFirstSummary = 2;

  /// The "recurring transactions posted" batch notice.
  static const int recurringPostedBatch = 3;

  /// The weekly automatic-backup reminder (Phase 6, Task 4). Exactly one
  /// pending at a time; the plugin replaces it on re-schedule.
  static const int autoBackup = 4;

  /// Base id for bill reminders; the i-th rule in a reschedule pass gets
  /// `billReminderBase + i`.
  static const int billReminderBase = 1000;

  /// Base id for budget threshold alerts; the i-th event in a batch gets
  /// `budgetAlertBase + i`.
  static const int budgetAlertBase = 2000;

  /// Base id for goal milestone alerts; the i-th event in a batch gets
  /// `goalMilestoneBase + i`.
  static const int goalMilestoneBase = 3000;
}

/// The app's [NotificationScheduler], built from the standard providers.
///
/// Override with a fake in tests via `overrideWithValue`.
final Provider<NotificationScheduler> notificationSchedulerProvider =
    Provider<NotificationScheduler>(NotificationScheduler.new);

/// Arms the reactive notification triggers.
///
/// Read once at app startup (see `BudgetWiseApp.initState`). Wires:
/// * budget threshold events → [NotificationScheduler.notifyBudgetAlerts];
/// * goal milestone events → [NotificationScheduler.notifyGoalMilestones];
/// * recurring-rule changes → [NotificationScheduler.rescheduleAll];
/// * ask-first pending changes → [NotificationScheduler.syncAskFirstSummary];
/// * notification-settings changes → [NotificationScheduler.rescheduleAll].
///
/// Scheduling never writes to any watched state, so the listeners cannot
/// loop back on themselves.
///
/// Implementation note: the settings/rule listeners subscribe to the raw
/// drift streams, not the [StreamProvider]s wrapping them. Riverpod 3
/// pauses a [StreamProvider]'s stream until it has an active external
/// listener (a widget or `container.listen`), so provider-build
/// `ref.listen` calls on those providers would never fire headlessly —
/// plain Dart subscriptions always flow. The [thresholdAlertsProvider]
/// and [pendingRecurringConfirmationsProvider] listeners use `ref.listen`
/// because those are state-based (not streams) and notify synchronously.
final Provider<void> notificationTriggersProvider = Provider<void>((ref) {
  // Demo mode is a sandbox: fake budgets and bills must never schedule
  // real notifications.
  if (ref.watch(demoModeActiveProvider)) {
    return;
  }
  final scheduler = ref.watch(notificationSchedulerProvider);
  final db = ref.watch(appDatabaseProvider);

  // Debounce: a settings/rules change can fan out to several emissions
  // at once. Collapsing them into one reschedule avoids hammering the
  // database with concurrent rescheduleAll runs.
  Timer? debounce;
  void triggerReschedule() {
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 100), () async {
      try {
        await scheduler.rescheduleAll();
      } on Object catch (e) {
        debugPrint('Notification reschedule failed: $e');
      }
    });
  }

  // Change detection: drift watch streams emit the current value on
  // subscription (sometimes more than once). Only an actual change from
  // the last seen value triggers a reschedule — the app explicitly
  // reschedules at startup, so initials must not fire.
  final lastSettingsValues = <String, String?>{};
  List<RecurringRule>? lastRules;

  final subscriptions = <StreamSubscription<dynamic>>[
    for (final key in _rescheduleSettingKeys)
      db.settingsDao.watchValue(key).listen((value) {
        if (lastSettingsValues.containsKey(key) &&
            lastSettingsValues[key] != value) {
          triggerReschedule();
        }
        lastSettingsValues[key] = value;
      }),
    db.recurringRulesDao.watchActiveRules().listen((rules) {
      // RecurringRule has value equality; an edit (amount, dates, pause)
      // changes the list and re-derives the reminders.
      if (lastRules != null && !listEquals(lastRules, rules)) {
        triggerReschedule();
      }
      lastRules = rules;
    }),
  ];
  ref
    ..onDispose(() {
      debounce?.cancel();
      for (final sub in subscriptions) {
        unawaited(sub.cancel());
      }
    })
    ..listen<List<ThresholdEvent>>(thresholdAlertsProvider, (
      previous,
      next,
    ) async {
      final seen = previous ?? const <ThresholdEvent>[];
      final fresh = [
        for (final event in next)
          if (!seen.contains(event)) event,
      ];
      if (fresh.isNotEmpty) {
        try {
          await scheduler.notifyBudgetAlerts(fresh);
        } on Object catch (e) {
          debugPrint('Notification budget alert failed: $e');
        }
      }
    })
    ..listen(pendingRecurringConfirmationsProvider, (_, _) async {
      try {
        await scheduler.syncAskFirstSummary();
      } on Object catch (e) {
        debugPrint('Notification ask-first sync failed: $e');
      }
    })
    ..listen<List<GoalMilestoneEvent>>(goalMilestoneAlertsProvider, (
      previous,
      next,
    ) async {
      final seen = previous ?? const <GoalMilestoneEvent>[];
      final fresh = [
        for (final event in next)
          if (!seen.contains(event)) event,
      ];
      if (fresh.isNotEmpty) {
        try {
          await scheduler.notifyGoalMilestones(fresh);
        } on Object catch (e) {
          debugPrint('Notification goal milestone failed: $e');
        }
      }
    });
});

/// Settings keys whose change re-derives the schedules.
///
/// Only user-facing keys: the internal bookkeeping keys
/// ([NotificationSettingKeys.digestAnchorEpochMs],
/// [NotificationSettingKeys.askFirstSummaryShown]) are written by the
/// scheduler itself and must not loop back into a reschedule.
const List<String> _rescheduleSettingKeys = [
  NotificationSettingKeys.enabled,
  NotificationSettingKeys.billReminders,
  NotificationSettingKeys.budgetAlerts,
  NotificationSettingKeys.digest,
  NotificationSettingKeys.recurringPosted,
  NotificationSettingKeys.quietHoursEnabled,
  NotificationSettingKeys.quietHoursStart,
  NotificationSettingKeys.quietHoursEnd,
  NotificationSettingKeys.digestTime,
  NotificationSettingKeys.digestFrequency,
  NotificationSettingKeys.billReminderDaysBefore,
  NotificationSettingKeys.billReminderTime,
  // Automatic-backup schedule keys: a change re-derives the weekly
  // trigger (the keep count and folder only affect backup runs, not the
  // schedule, so they are not watched here).
  BackupSettingKeys.autoBackupEnabled,
  BackupSettingKeys.autoBackupDayOfWeek,
  BackupSettingKeys.autoBackupTimeMinutes,
];

/// A composed digest notification.
class DigestContent {
  /// Creates the digest content.
  const new({required this.title, required this.body});

  /// The notification title ("Daily digest" / "Weekly digest").
  final String title;

  /// "Yesterday you spent X[; {budget}: Y remaining]".
  final String body;
}

/// Schedules every notification kind: bill reminders, budget threshold
/// alerts, the spending digest, recurring-posted notices, and the
/// ask-first summary.
///
/// All scheduling routes through the [NotificationsService] (which
/// applies the [NotificationSchedulingPolicy]: master/per-type toggles
/// and quiet-hours shifting). The scheduler additionally consults the
/// policy itself before scheduling, so tests with a fake service observe
/// the same gating and shifting the real service applies — applying the
/// policy twice is safe because both passes are idempotent (a disabled
/// type stays skipped; a shifted time is already outside quiet hours).
///
/// Every method takes an optional `now` so tests can inject a fake clock;
/// production passes nothing and uses the wall clock.
class NotificationScheduler {
  /// Creates the scheduler on the given ref.
  new(this._ref);

  final Ref _ref;

  AppDatabase get _db => _ref.read(appDatabaseProvider);

  NotificationSettings get _settings => _ref.read(notificationSettingsProvider);

  NotificationsService get _service => _ref.read(notificationsServiceProvider);

  NotificationSchedulingPolicy get _policy =>
      _ref.read(notificationPolicyProvider);

  LockSettings get _lockSettings => _ref.read(lockSettingsProvider);

  /// Resolves the strings bundle for a scheduling pass.
  ///
  /// When the app lock is enabled and the caller used the default
  /// English bundle (the production path — tests inject their own
  /// fakes), every notification is scheduled with masked generic
  /// content ([MaskedNotificationStrings]) so amounts, names, counts,
  /// and dates never leak onto the device lock screen. A notification
  /// scheduled while unlocked can still be on screen (or fire) after
  /// the app locks, so masking follows the *enabled* state, not the
  /// momentary lock state. Payloads are untouched: the OS never
  /// displays them, so tap → unlock → deep-link still lands on the
  /// right screen.
  Future<NotificationStrings> _maskingStrings(
    NotificationStrings strings,
  ) async {
    if (identical(strings, const EnglishNotificationStrings()) &&
        await _lockSettings.isLockEnabled()) {
      return const MaskedNotificationStrings();
    }
    return strings;
  }

  /// Recomputes every scheduled notification from current state.
  ///
  /// The boot-time entry point (also run on app start/resume and whenever
  /// rules or notification settings change): cancels everything the
  /// plugin still holds, then re-derives bill reminders, the rolling
  /// digest, the ask-first summary, and the automatic-backup trigger.
  /// When the master switch is off, everything is cancelled and nothing
  /// is scheduled — except the auto-backup bookkeeping, which still runs
  /// so the stored next-run stays in sync with the backup schedule (the
  /// service drops the reminder notification itself when notifications
  /// are disabled; the backup engine's due-check does not need it).
  ///
  /// The bill reminders, the digest, and the auto-backup trigger form one
  /// rolling window: the [selectScheduledWindow] keeps only the most
  /// imminent specs up to the platform cap ([scheduledWindowLimitFor] —
  /// 64 on iOS, uncapped on Android), so the pending set always covers
  /// the upcoming window and a later reschedule (app start/resume, rule
  /// or settings change) rolls it forward as earlier notifications fire.
  /// Immediate-fire notifications (budget alerts, the posted batch, the
  /// ask-first summary) bypass the window — they are delivered at once,
  /// not kept pending.
  Future<void> rescheduleAll({DateTime? now}) async {
    await _service.cancelAll();
    final autoBackupFireAt = await _syncAutoBackupNextRun(now);
    if (!await _settings.isEnabled()) {
      return;
    }
    await ensureLocalTimeZone();
    final effectiveNow = now ?? tz.TZDateTime.now(tz.local);
    final effectiveStrings = await _maskingStrings(
      const EnglishNotificationStrings(),
    );
    final specs = <ScheduledNotification>[];
    if (await _policy.canSchedule(NotificationChannelId.billReminders)) {
      specs.addAll(
        await _buildBillReminderSpecs(
          now: effectiveNow,
          strings: effectiveStrings,
        ),
      );
    }
    ScheduledNotification? digestSpec;
    if (await _policy.canSchedule(NotificationChannelId.digest)) {
      digestSpec = await _buildDigestSpec(
        now: effectiveNow,
        strings: effectiveStrings,
      );
      specs.add(digestSpec);
    }
    if (autoBackupFireAt != null &&
        await _policy.canSchedule(NotificationChannelId.autoBackup)) {
      specs.add(
        _buildAutoBackupSpec(
          fireAt: autoBackupFireAt,
          strings: effectiveStrings,
        ),
      );
    }
    await _scheduleWindow(specs);
    if (digestSpec != null) {
      await _settings.setDigestAnchor(digestSpec.fireAt);
    }
    await syncAskFirstSummary(now: effectiveNow);
  }

  /// Schedules [specs] through the rolling window.
  ///
  /// Applies the platform cap ([scheduledWindowLimitFor]) via the pure
  /// [selectScheduledWindow], then schedules the survivors. Ids were
  /// assigned when the specs were built and are untouched by the
  /// selection, so identical passes produce identical schedules.
  Future<void> _scheduleWindow(List<ScheduledNotification> specs) async {
    final selected = selectScheduledWindow(
      specs,
      limit: scheduledWindowLimitFor(defaultTargetPlatform),
    );
    for (final spec in selected) {
      await _service.scheduleNotification(
        id: spec.id,
        title: spec.title,
        body: spec.body,
        scheduledAt: spec.fireAt,
        payload: spec.payload,
        channel: spec.channel,
      );
    }
  }

  /// Schedules one reminder per active recurring rule.
  ///
  /// Builds the reminder specs and schedules them through the rolling
  /// window ([_scheduleWindow]) — on iOS only the most imminent
  /// [iosScheduledNotificationLimit] survive. See [_buildBillReminderSpecs]
  /// for the reminder semantics.
  Future<void> scheduleBillReminders({
    DateTime? now,
    NotificationStrings strings = const EnglishNotificationStrings(),
  }) async {
    final effectiveStrings = await _maskingStrings(strings);
    if (!await _policy.canSchedule(NotificationChannelId.billReminders)) {
      return;
    }
    await ensureLocalTimeZone();
    final effectiveNow = now ?? tz.TZDateTime.now(tz.local);
    await _scheduleWindow(
      await _buildBillReminderSpecs(
        now: effectiveNow,
        strings: effectiveStrings,
      ),
    );
  }

  /// Builds one [ScheduledNotification] per active recurring rule.
  ///
  /// The reminder fires [NotificationSettings.billReminderDaysBefore]
  /// days before the rule's next unresolved due date at
  /// [NotificationSettings.billReminderTime] local time. A due date
  /// counts as resolved when its occurrence was posted (auto-post or a
  /// confirmed ask-first) or permanently skipped — reminders never nag
  /// about settled occurrences. Rules whose schedule yields no future
  /// reminder (ended, exhausted) contribute no spec.
  ///
  /// Ids are `billReminderBase + index` in rule order and the
  /// [ScheduledNotification.windowKey] is `'bill:<ruleId>'`, so the
  /// rolling-window selection can trim by imminence without renumbering.
  Future<List<ScheduledNotification>> _buildBillReminderSpecs({
    required DateTime now,
    required NotificationStrings strings,
  }) async {
    final daysBefore = await _settings.billReminderDaysBefore();
    final reminderMinutes = await _settings.billReminderTime();
    final rules = await _db.recurringRulesDao.getRules();
    final specs = <ScheduledNotification>[];
    for (final rule in rules) {
      final dueDate = await _nextRemindableDueDate(
        rule,
        now,
        daysBefore,
        reminderMinutes,
      );
      if (dueDate == null) {
        continue;
      }
      final fireAt = await _policy.resolveScheduledTime(
        billReminderFireTime(
          dueDate: dueDate,
          daysBefore: daysBefore,
          reminderMinutes: reminderMinutes,
          location: tz.local,
        ),
      );
      final daysUntil = _wholeDaysBetween(dateOnly(now), dueDate);
      specs.add(
        ScheduledNotification(
          windowKey: 'bill:${rule.id}',
          fireAt: fireAt,
          id: NotificationIds.billReminderBase + specs.length,
          title: strings.billReminderTitle(rule.name),
          body: strings.billReminderBody(
            amount: formatMoney(
              Money(
                minorUnits: rule.amountMinor,
                currencyCode: rule.currencyCode,
              ),
            ),
            daysUntilDue: daysUntil,
          ),
          payload: NotificationPayload(
            type: NotificationPayloadType.billReminder,
            id: rule.id,
          ),
          channel: NotificationChannelId.billReminders,
        ),
      );
    }
    return specs;
  }

  /// Schedules the next spending digest (exactly one pending at a time).
  ///
  /// Builds the digest spec and schedules it through the rolling window
  /// ([_scheduleWindow]). See [_buildDigestSpec] for the rolling-schedule
  /// semantics.
  Future<void> scheduleDigest({
    DateTime? now,
    NotificationStrings strings = const EnglishNotificationStrings(),
  }) async {
    final effectiveStrings = await _maskingStrings(strings);
    if (!await _policy.canSchedule(NotificationChannelId.digest)) {
      return;
    }
    await ensureLocalTimeZone();
    final effectiveNow = now ?? tz.TZDateTime.now(tz.local);
    final spec = await _buildDigestSpec(
      now: effectiveNow,
      strings: effectiveStrings,
    );
    await _scheduleWindow([spec]);
    await _settings.setDigestAnchor(spec.fireAt);
  }

  /// Builds the rolling digest spec.
  ///
  /// The rolling schedule: after each fire the next digest is derived from
  /// the stored anchor (see [nextDigestFireTime]), so at most one digest
  /// notification exists and a missed week never spams catch-up. The body
  /// reports yesterday's expense spend per currency plus the remaining
  /// amount of the most at-risk budget, computed from data as of schedule
  /// time — every app start refreshes the pending digest, so the content
  /// stays within hours of fresh. The fixed id is [NotificationIds.digest]
  /// and the window key is `'digest'`.
  Future<ScheduledNotification> _buildDigestSpec({
    required DateTime now,
    required NotificationStrings strings,
  }) async {
    final frequency = await _settings.digestFrequency();
    final timeMinutes = await _settings.digestTime();
    final anchor = await _settings.digestAnchor();
    final fireAt = await _policy.resolveScheduledTime(
      nextDigestFireTime(
        now: now,
        frequency: frequency,
        timeMinutes: timeMinutes,
        anchor: anchor,
        location: tz.local,
      ),
    );
    final content = await buildDigestContent(
      fireDate: dateOnly(fireAt),
      strings: strings,
    );
    return ScheduledNotification(
      windowKey: 'digest',
      fireAt: fireAt,
      id: NotificationIds.digest,
      title: content.title,
      body: content.body,
      payload: NotificationPayload(
        type: NotificationPayloadType.digest,
        id: _isoDate(fireAt),
      ),
      channel: NotificationChannelId.digest,
    );
  }

  /// (Re)schedules the weekly automatic-backup trigger notification.
  ///
  /// Public so the backup engine can refresh the trigger right after a
  /// backup run or a settings change without rebuilding every schedule.
  /// When automatic backups are disabled this cancels the trigger and
  /// clears the stored next-run instead.
  ///
  /// The notification is a *reminder*, not the backup mechanism: local
  /// notifications cannot execute code, so the backup itself runs from
  /// the engine's due-check on app start/resume (see `AutoBackupEngine`).
  /// Backups are not time-critical, so the inexact-alarm fallback the
  /// [NotificationsService] applies without the exact-alarm grant is the
  /// desired behavior here — the engine's catch-up makes exactness
  /// unnecessary (see DECISIONS.md).
  Future<void> scheduleAutoBackupTrigger({
    DateTime? now,
    NotificationStrings strings = const EnglishNotificationStrings(),
  }) async {
    final fireAt = await _syncAutoBackupNextRun(now);
    if (fireAt == null) {
      return;
    }
    await ensureLocalTimeZone();
    await _scheduleWindow([
      _buildAutoBackupSpec(fireAt: fireAt, strings: strings),
    ]);
  }

  /// Recomputes the next automatic-backup fire time and persists it as
  /// the engine due-check's next-run.
  ///
  /// Returns the (quiet-hours-shifted) fire time, or null when automatic
  /// backups are disabled — in which case the pending trigger is
  /// cancelled and the stored next-run cleared. Runs on every
  /// [rescheduleAll] pass so the stored next-run tracks the backup
  /// schedule even when the notifications master switch is off.
  Future<tz.TZDateTime?> _syncAutoBackupNextRun(DateTime? now) async {
    final backupSettings = BackupSettings(_db.settingsDao);
    if (!await backupSettings.isAutoBackupEnabled()) {
      await _service.cancelNotification(NotificationIds.autoBackup);
      await backupSettings.setAutoBackupNextRun(null);
      return null;
    }
    await ensureLocalTimeZone();
    final effectiveNow = now ?? tz.TZDateTime.now(tz.local);
    final schedule = AutoBackupSchedule(
      dayOfWeek: await backupSettings.autoBackupDayOfWeek(),
      timeMinutes: await backupSettings.autoBackupTimeMinutes(),
    );
    final fireAt = await _policy.resolveScheduledTime(
      nextAutoBackupFireTime(
        now: effectiveNow,
        schedule: schedule,
        location: tz.local,
      ),
    );
    await backupSettings.setAutoBackupNextRun(fireAt);
    return fireAt;
  }

  /// Builds the automatic-backup trigger spec for [fireAt].
  ///
  /// The fixed id is [NotificationIds.autoBackup] and the window key is
  /// `'autoBackup'`; the payload carries the `autoBackup` type so a tap
  /// deep-links to the backup settings screen.
  ScheduledNotification _buildAutoBackupSpec({
    required tz.TZDateTime fireAt,
    required NotificationStrings strings,
  }) {
    return ScheduledNotification(
      windowKey: 'autoBackup',
      fireAt: fireAt,
      id: NotificationIds.autoBackup,
      title: strings.autoBackupTriggerTitle(),
      body: strings.autoBackupTriggerBody(),
      payload: const NotificationPayload(
        type: NotificationPayloadType.autoBackup,
        id: '',
      ),
      channel: NotificationChannelId.autoBackup,
    );
  }

  /// Composes the digest content for a digest firing on [fireDate].
  ///
  /// "Yesterday" is the day before the fire date. Spend is expense-only,
  /// per currency, via the reports aggregate; the budget clause covers the
  /// most at-risk active budget (see [rankBudgetsByRisk]) and is omitted
  /// when no budget exists.
  Future<DigestContent> buildDigestContent({
    required DateTime fireDate,
    NotificationStrings strings = const EnglishNotificationStrings(),
  }) async {
    final yesterday = dayBefore(dateOnly(fireDate));
    final totals = await _db.reportsDao.sumByType(
      ReportFilter(
        period: DatePeriod(start: yesterday, end: yesterday),
        types: const {TransactionType.expense},
      ),
    );
    final spendParts = [
      for (final total in totals)
        formatMoney(
          Money(minorUnits: total.totalMinor, currencyCode: total.currencyCode),
        ),
    ];
    final spendPart = spendParts.isEmpty
        ? strings.digestNoSpendPart()
        : strings.digestSpendPart(spendParts.join(', '));
    final weekly = await _settings.digestFrequency() == DigestFrequency.weekly;
    final topBudget = await _topRiskBudget();
    String? clause;
    if (topBudget != null) {
      final remaining = topBudget.aggregate.progress.remainingMinor;
      final currencyCode = topBudget.budget.currencyCode;
      clause = remaining >= 0
          ? strings.digestBudgetRemaining(
              budgetName: topBudget.budget.name,
              amount: formatMoney(
                Money(minorUnits: remaining, currencyCode: currencyCode),
              ),
            )
          : strings.digestBudgetOver(
              budgetName: topBudget.budget.name,
              amount: formatMoney(
                Money(minorUnits: -remaining, currencyCode: currencyCode),
              ),
            );
    }
    return DigestContent(
      title: strings.digestTitle(weekly: weekly),
      body: clause == null ? spendPart : '$spendPart; $clause',
    );
  }

  /// Fires one notification per threshold [events] batch entry.
  ///
  /// Called by the [notificationTriggersProvider] listener with exactly
  /// the events Phase 2's [ThresholdAlerts] notifier newly emitted —
  /// dedupe is the tracker's job (once per budget/period/threshold per
  /// session); this method never re-fires on its own. Each notification
  /// fires immediately (subject to quiet-hours shifting).
  Future<void> notifyBudgetAlerts(
    List<ThresholdEvent> events, {
    DateTime? now,
    NotificationStrings strings = const EnglishNotificationStrings(),
  }) async {
    final effectiveStrings = await _maskingStrings(strings);
    if (events.isEmpty) {
      return;
    }
    if (!await _policy.canSchedule(NotificationChannelId.budgetAlerts)) {
      return;
    }
    await ensureLocalTimeZone();
    final fireAt = await _policy.resolveScheduledTime(
      _zonedNow(now ?? tz.TZDateTime.now(tz.local), tz.local),
    );
    var index = 0;
    for (final event in events) {
      await _service.scheduleNotification(
        id: NotificationIds.budgetAlertBase + index,
        title: effectiveStrings.budgetAlertTitle(),
        body: effectiveStrings.budgetAlertBody(
          budgetName: event.budgetName,
          thresholdBps: event.thresholdBps,
        ),
        scheduledAt: fireAt,
        payload: NotificationPayload(
          type: NotificationPayloadType.budgetAlert,
          id: event.budgetId,
        ),
        channel: NotificationChannelId.budgetAlerts,
      );
      index++;
    }
  }

  /// Fires one notification per goal milestone [events] batch entry.
  ///
  /// Called by the [notificationTriggersProvider] listener with exactly
  /// the events [GoalMilestoneAlerts] newly emitted — dedupe is the
  /// tracker's job (once per goal/milestone ever, persisted in the
  /// Settings table); this method never re-fires on its own. Each
  /// notification fires immediately (subject to quiet-hours shifting),
  /// like the budget threshold alerts.
  Future<void> notifyGoalMilestones(
    List<GoalMilestoneEvent> events, {
    DateTime? now,
    NotificationStrings strings = const EnglishNotificationStrings(),
  }) async {
    final effectiveStrings = await _maskingStrings(strings);
    if (events.isEmpty) {
      return;
    }
    if (!await _policy.canSchedule(NotificationChannelId.goalMilestones)) {
      return;
    }
    await ensureLocalTimeZone();
    final fireAt = await _policy.resolveScheduledTime(
      _zonedNow(now ?? tz.TZDateTime.now(tz.local), tz.local),
    );
    var index = 0;
    for (final event in events) {
      await _service.scheduleNotification(
        id: NotificationIds.goalMilestoneBase + index,
        title: effectiveStrings.goalMilestoneTitle(),
        body: effectiveStrings.goalMilestoneBody(
          goalName: event.goalName,
          milestoneBps: event.milestoneBps,
        ),
        scheduledAt: fireAt,
        payload: NotificationPayload(
          type: NotificationPayloadType.goalMilestone,
          id: event.goalId,
        ),
        channel: NotificationChannelId.goalMilestones,
      );
      index++;
    }
  }

  /// Fires the grouped "recurring transactions posted" notice.
  ///
  /// One notification per catch-up run that posted [count] occurrences —
  /// never one per transaction. The payload id is the posting date
  /// (`yyyy-MM-dd`): the notice is about a batch, not a single entity
  /// (see DECISIONS.md).
  Future<void> notifyRecurringPosted({
    required int count,
    required DateTime date,
    DateTime? now,
    NotificationStrings strings = const EnglishNotificationStrings(),
  }) async {
    final effectiveStrings = await _maskingStrings(strings);
    if (count <= 0) {
      return;
    }
    if (!await _policy.canSchedule(NotificationChannelId.recurringPosted)) {
      return;
    }
    await ensureLocalTimeZone();
    final fireAt = await _policy.resolveScheduledTime(
      _zonedNow(now ?? tz.TZDateTime.now(tz.local), tz.local),
    );
    await _service.scheduleNotification(
      id: NotificationIds.recurringPostedBatch,
      title: effectiveStrings.recurringPostedTitle(),
      body: effectiveStrings.recurringPostedBody(count),
      scheduledAt: fireAt,
      payload: NotificationPayload(
        type: NotificationPayloadType.recurringPosted,
        id: _isoDate(date),
      ),
      channel: NotificationChannelId.recurringPosted,
    );
  }

  /// Keeps the ask-first "needs confirmation" summary in sync.
  ///
  /// Fires one summary notification for the current pending set and
  /// cancels it when nothing is pending. The shown-set
  /// (`askFirstSummaryShownFor`) dedupes: an unchanged set never
  /// re-notifies, so the summary nags exactly once per new pending —
  /// confirming or dismissing one occurrence re-fires for the rest. The
  /// payload carries the oldest pending's rule id so the tap handler can
  /// deep-link to the confirm UI (the upcoming-bills screen, Phase 4
  /// Task 5).
  Future<void> syncAskFirstSummary({
    DateTime? now,
    NotificationStrings strings = const EnglishNotificationStrings(),
  }) async {
    final effectiveStrings = await _maskingStrings(strings);
    await ensureLocalTimeZone();
    final effectiveNow = now ?? tz.TZDateTime.now(tz.local);
    final pendings = await _ref
        .read(recurringEngineProvider)
        .pendingConfirmations(now: effectiveNow);
    if (pendings.isEmpty) {
      await _service.cancelNotification(NotificationIds.askFirstSummary);
      await _settings.setAskFirstSummaryShownFor(const <String>[]);
      return;
    }
    final key = [
      for (final pending in pendings)
        '${pending.rule.id}|${_isoDate(pending.dueDate)}',
    ]..sort();
    if (_stringListsEqual(await _settings.askFirstSummaryShownFor(), key)) {
      return;
    }
    if (!await _policy.canSchedule(NotificationChannelId.recurringPosted)) {
      return;
    }
    await ensureLocalTimeZone();
    final fireAt = await _policy.resolveScheduledTime(
      _zonedNow(effectiveNow, tz.local),
    );
    await _service.scheduleNotification(
      id: NotificationIds.askFirstSummary,
      title: effectiveStrings.askFirstSummaryTitle(),
      body: effectiveStrings.askFirstSummaryBody(pendings.length),
      scheduledAt: fireAt,
      payload: NotificationPayload(
        type: NotificationPayloadType.recurringPosted,
        id: pendings.first.rule.id,
      ),
      channel: NotificationChannelId.recurringPosted,
    );
    await _settings.setAskFirstSummaryShownFor(key);
  }

  /// The most at-risk active budget view, or null when there are no
  /// active budgets.
  ///
  /// Reads the settled stream values one-shot (not reactively): the
  /// digest needs concrete numbers at schedule time.
  Future<BudgetView?> _topRiskBudget() async {
    final budgets = await _readStreamOnce(activeBudgetsProvider);
    final views = <BudgetView>[];
    for (final budget in budgets) {
      final view = await _readStreamOnce(budgetViewProvider(budget.id));
      if (view != null) {
        views.add(view);
      }
    }
    final ranked = rankBudgetsByRisk(views);
    return ranked.isEmpty ? null : ranked.first;
  }

  /// One-shot read of a [StreamProvider]'s current value.
  ///
  /// `provider.future` never resolves for a provider with no active
  /// listener (a [StreamProvider] only subscribes to its stream once
  /// listened to), and the scheduler reads imperatively from async
  /// methods — outside any build — so it holds a subscription open until
  /// the first data or error event arrives instead. `fireImmediately`
  /// covers the already-settled case with no race.
  Future<T> _readStreamOnce<T>(StreamProvider<T> provider) {
    final completer = Completer<T>();
    final sub = _ref.listen<AsyncValue<T>>(provider, (_, next) {
      next.when(
        data: (value) {
          if (!completer.isCompleted) completer.complete(value);
        },
        error: (error, stackTrace) {
          if (!completer.isCompleted) {
            completer.completeError(error, stackTrace);
          }
        },
        loading: () {},
      );
    }, fireImmediately: true);
    return completer.future.whenComplete(sub.close);
  }

  /// The next due date of [rule] that still needs a reminder, or null.
  ///
  /// Skips occurrences already posted (auto-post or confirmed ask-first)
  /// or permanently skipped, and occurrences whose reminder time already
  /// passed — the first occurrence with a future reminder wins. The scan
  /// is bounded (400 occurrences) so an ended or exhausted schedule
  /// simply yields no reminder.
  Future<DateTime?> _nextRemindableDueDate(
    RecurringRule rule,
    DateTime now,
    int daysBefore,
    int reminderMinutes,
  ) async {
    final schedule = RecurrenceSchedule(
      frequency: rule.frequency,
      interval: rule.interval,
      startDate: rule.startDate,
      endDate: rule.endDate,
      maxOccurrences: rule.maxOccurrences,
    );
    final posted = (await _db.transactionsDao.getPostedDueDates(rule.id))
        .map(dateOnly)
        .toSet();
    final skipped = (await _db.recurringRulesDao.getSkippedDates(rule.id))
        .map(dateOnly)
        .toSet();
    final resolved = <DateTime>{...posted, ...skipped};
    final nowZoned = _zonedNow(now, tz.local);
    var candidate = ScheduleGenerator.nextRunAfter(
      schedule,
      dayBefore(dateOnly(now)),
    );
    for (var i = 0; i < 400 && candidate != null; i++) {
      final day = dateOnly(candidate);
      if (!resolved.contains(day)) {
        final fireAt = billReminderFireTime(
          dueDate: day,
          daysBefore: daysBefore,
          reminderMinutes: reminderMinutes,
          location: tz.local,
        );
        if (fireAt.isAfter(nowZoned)) {
          return day;
        }
      }
      candidate = ScheduleGenerator.nextRunAfter(schedule, candidate);
    }
    return null;
  }
}

/// Interprets [now] as wall-clock time in [location].
///
/// Scheduler methods take an injectable `now` for tests. Production always
/// passes `DateTime.now()` (device-local, and `tz.local` is the device
/// zone), so this is the identity there; tests pass naive wall-clock
/// times that must be read in the schedule's zone rather than the VM's
/// zone — comparing instants directly would shift them by the zone offset.
tz.TZDateTime _zonedNow(DateTime now, tz.Location location) => tz.TZDateTime(
  location,
  now.year,
  now.month,
  now.day,
  now.hour,
  now.minute,
  now.second,
  now.millisecond,
  now.microsecond,
);

/// The wall-clock fire time of a bill reminder: [daysBefore] days before
/// [dueDate] at [reminderMinutes] minutes since local midnight.
///
/// Pure and tz-aware: the date arithmetic is calendar-based (never
/// `Duration`), so a DST transition between now and the due date cannot
/// shift the wall-clock time.
tz.TZDateTime billReminderFireTime({
  required DateTime dueDate,
  required int daysBefore,
  required int reminderMinutes,
  required tz.Location location,
}) {
  final d = dateOnly(dueDate);
  // Calendar subtraction via the DateTime constructor's normalization
  // (day 0 rolls into the previous month) — no Duration math, so DST
  // transitions cannot move the wall-clock time.
  final remindDay = DateTime(d.year, d.month, d.day - daysBefore);
  return tz.TZDateTime(
    location,
    remindDay.year,
    remindDay.month,
    remindDay.day,
    reminderMinutes ~/ 60,
    reminderMinutes % 60,
  );
}

/// The next fire time of the rolling digest schedule.
///
/// Daily: the next [timeMinutes] o'clock strictly after [now]. Weekly:
/// seven days after the last scheduled fire ([anchor]), normalized to the
/// current digest time — the weekday stays stable across reschedules. A
/// missing anchor (first schedule), a missed week, or an anchor older
/// than a week falls back to the next daily slot: the digest never spams
/// catch-up after a long absence.
tz.TZDateTime nextDigestFireTime({
  required DateTime now,
  required DigestFrequency frequency,
  required int timeMinutes,
  required DateTime? anchor,
  required tz.Location location,
}) {
  final hour = timeMinutes ~/ 60;
  final minute = timeMinutes % 60;
  tz.TZDateTime atTime(DateTime day) =>
      tz.TZDateTime(location, day.year, day.month, day.day, hour, minute);
  final nowZoned = _zonedNow(now, location);
  final todayAt = atTime(dateOnly(now));
  final nextDaily = todayAt.isAfter(nowZoned)
      ? todayAt
      : atTime(dayAfter(dateOnly(now)));
  if (frequency == DigestFrequency.daily) {
    return nextDaily;
  }
  if (anchor != null) {
    final a = dateOnly(anchor);
    final rolled = atTime(DateTime(a.year, a.month, a.day + 7));
    if (rolled.isAfter(nowZoned)) {
      return rolled;
    }
  }
  return nextDaily;
}

/// Whole calendar days from [a] to [b] (both date-only), via UTC midnights
/// so DST transitions cannot skew the count.
int _wholeDaysBetween(DateTime a, DateTime b) {
  final ua = DateTime.utc(a.year, a.month, a.day);
  final ub = DateTime.utc(b.year, b.month, b.day);
  return ub.difference(ua).inDays;
}

/// `yyyy-MM-dd` for payload ids and the ask-first shown-set keys.
String _isoDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

bool _stringListsEqual(List<String> a, List<String> b) {
  if (a.length != b.length) {
    return false;
  }
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}
