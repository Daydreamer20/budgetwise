import 'dart:async';

import 'package:budgetwise/core/routing/app_router.dart';
import 'package:budgetwise/core/theme/app_theme.dart';
import 'package:budgetwise/features/backup/data/auto_backup_providers.dart';
import 'package:budgetwise/features/demo/data/demo_mode_state.dart';
import 'package:budgetwise/features/demo/presentation/demo_mode_banner.dart';
import 'package:budgetwise/features/notifications/data/notification_providers.dart';
import 'package:budgetwise/features/notifications/data/notification_scheduler.dart';
import 'package:budgetwise/features/notifications/data/notification_tap_handler.dart';
import 'package:budgetwise/features/recurring/data/recurring_providers.dart';
import 'package:budgetwise/features/security/data/app_lock.dart';
import 'package:budgetwise/features/security/data/lock_settings.dart';
import 'package:budgetwise/features/security/data/window_security.dart';
import 'package:budgetwise/features/settings/data/app_settings_providers.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Root widget of the BudgetWise app.
///
/// Wires Riverpod, dynamic color (Android 12+), the Material 3 theme,
/// localization, and the go_router shell together. Also owns the
/// startup triggers: the notifications service init and the
/// catch-up-then-reschedule boot sequence both run once at startup (and
/// the boot sequence again on every app resume), always off the critical
/// path (fire-and-forget with error logging).
class BudgetWiseApp extends ConsumerStatefulWidget {
  /// Creates the app widget.
  const new({super.key});

  @override
  ConsumerState<BudgetWiseApp> createState() => _BudgetWiseAppState();
}

class _BudgetWiseAppState extends ConsumerState<BudgetWiseApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Arms the reactive notification triggers: threshold events fire
    // budget alerts, and rule/settings/pending changes re-derive the
    // schedules. Scheduling never writes to watched state, so the
    // listeners cannot loop.
    ref
      ..read(notificationTriggersProvider)
      // Arms the automatic-backup keep-count trigger: lowering the keep
      // count prunes old automatic backups immediately.
      ..read(autoBackupTriggersProvider);
    // Fire-and-forget: notifications init, the boot sequence, and the
    // app-switcher privacy must never block app startup.
    unawaited(_initNotifications());
    unawaited(_bootSequence());
    unawaited(_initWindowSecurity());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      // Backgrounding starts the auto-lock timer (immediate when the
      // delay is 0).
      unawaited(ref.read(appLockProvider.notifier).onBackgrounded());
    } else if (state == AppLifecycleState.resumed) {
      // Foregrounding locks when the auto-lock delay has elapsed.
      unawaited(ref.read(appLockProvider.notifier).onForegrounded());
      unawaited(_bootSequence());
    }
  }

  /// Initializes the notifications plugin and timezone database off the
  /// critical path.
  ///
  /// Channel creation needs localized names, which this widget's context
  /// cannot provide (it sits above MaterialApp); the settings screen
  /// creates the channels with localized names when the user enables
  /// notifications, and `scheduleNotification` falls back to English
  /// names otherwise.
  Future<void> _initNotifications() async {
    try {
      await ref
          .read(notificationsServiceProvider)
          .init(
            // A tapped notification deep-links to its entity screen. The
            // payload → route mapping lives in `routeForPayload`
            // (unit-tested without the plugin); a missing or unparseable
            // payload opens the dashboard.
            onNotificationTap: (payload) {
              ref.read(appRouterProvider).go(routeForPayload(payload));
            },
          );
      debugPrint('NotificationsService: initialized');
    } on Object catch (e) {
      debugPrint('NotificationsService init failed: $e');
    }
  }

  /// Applies the native app-switcher privacy (Android FLAG_SECURE /
  /// iOS blur overlay) whenever the app lock is enabled, and keeps it in
  /// sync with the setting afterwards.
  ///
  /// The flag follows the *enabled* state rather than the momentary lock
  /// state: with a grace-period auto-lock the app can be backgrounded
  /// while still unlocked, and the app-switcher thumbnail is captured at
  /// background time.
  Future<void> _initWindowSecurity() async {
    try {
      final security = ref.read(windowSecurityProvider);
      await security.setSecure(
        secure: await ref.read(lockSettingsProvider).isLockEnabled(),
      );
      ref.listen(lockEnabledProvider, (_, next) {
        final secure = next.value ?? false;
        unawaited(security.setSecure(secure: secure));
      });
    } on Object catch (e) {
      debugPrint('WindowSecurity init failed: $e');
    }
  }

  /// The startup/resume sequence: recurring catch-up first, then
  /// notification bookkeeping, then the automatic-backup due-check.
  ///
  /// Skipped entirely in demo mode: the sandbox never posts recurring
  /// occurrences, never schedules notifications for fake bills, and never
  /// backs up the demo database.
  ///
  /// 1. `runCatchUp()` posts due auto-post occurrences and computes the
  ///    ask-first pendings.
  /// 2. `rescheduleAll()` re-derives bill reminders, the rolling digest,
  ///    the ask-first summary, and the automatic-backup trigger from the
  ///    post-catch-up state (and clears the plugin's pending set when the
  ///    master switch is off).
  /// 3. `notifyRecurringPosted()` fires one grouped notice per catch-up
  ///    run that posted at least one occurrence — deliberately after
  ///    `rescheduleAll()` so its `cancelAll()` cannot eat the notice.
  /// 4. `runDueBackup()` runs the automatic backup when its stored
  ///    next-run has passed (catch-up for a missed week — at most one
  ///    run, never a backfill).
  ///
  /// Errors are logged, never surfaced: a failing engine or scheduler
  /// must not break app startup or resume. Afterwards the
  /// pending-confirmations provider is invalidated so any UI showing
  /// ask-first pendings picks up the new run's results.
  Future<void> _bootSequence() async {
    if (ref.read(demoModeActiveProvider)) {
      return;
    }
    var posted = 0;
    try {
      final run = await ref.read(recurringEngineProvider).runCatchUp();
      posted = run.postedCount;
      debugPrint(
        'RecurringEngine: posted ${run.postedCount}, '
        '${run.pendingCount} pending confirmation(s)',
      );
      if (mounted) ref.invalidate(pendingRecurringConfirmationsProvider);
    } on Object catch (e) {
      debugPrint('RecurringEngine catch-up failed: $e');
    }
    final scheduler = ref.read(notificationSchedulerProvider);
    try {
      await scheduler.rescheduleAll();
    } on Object catch (e) {
      debugPrint('Notification reschedule failed: $e');
    }
    if (posted > 0) {
      try {
        await scheduler.notifyRecurringPosted(
          count: posted,
          date: DateTime.now(),
        );
      } on Object catch (e) {
        debugPrint('Recurring-posted notice failed: $e');
      }
    }
    try {
      await ref.read(autoBackupEngineProvider).runDueBackup();
    } on Object catch (e) {
      debugPrint('Auto-backup due check failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    // Appearance + locale preferences. Defaults reproduce the
    // pre-settings behavior (system theme, dynamic colors on, default
    // seed, system locale) while the settings rows are missing.
    final themeMode = ref.watch(themeModeProvider).value ?? ThemeMode.system;
    final dynamicColorEnabled =
        ref.watch(dynamicColorEnabledProvider).value ?? true;
    final seedColor = ref.watch(seedColorProvider).value ?? kSeedColor;
    final localeOverride = ref.watch(localeOverrideProvider).value;
    return DynamicColorBuilder(
      builder: (lightDynamic, darkDynamic) {
        return MaterialApp.router(
          onGenerateTitle: (context) => AppLocalizations.of(context)!.appTitle,
          theme: AppTheme.light(
            dynamicColorEnabled ? lightDynamic : null,
            seedColor,
          ),
          darkTheme: AppTheme.dark(
            dynamicColorEnabled ? darkDynamic : null,
            seedColor,
          ),
          themeMode: themeMode,
          locale: localeOverride,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => DemoModeBanner(child: child),
          routerConfig: router,
        );
      },
    );
  }
}
