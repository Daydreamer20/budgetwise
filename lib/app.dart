import 'dart:async';

import 'package:budgetwise/core/routing/app_router.dart';
import 'package:budgetwise/core/theme/app_theme.dart';
import 'package:budgetwise/features/notifications/data/notification_providers.dart';
import 'package:budgetwise/features/recurring/data/recurring_providers.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Root widget of the BudgetWise app.
///
/// Wires Riverpod, dynamic color (Android 12+), the Material 3 theme,
/// localization, and the go_router shell together. Also owns the
/// startup triggers: the notifications service init and the recurring
/// engine catch-up both run once at startup (and the engine again on
/// every app resume), always off the critical path (fire-and-forget with
/// error logging).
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
    // Fire-and-forget: notifications init and recurring catch-up must
    // never block app startup.
    unawaited(_initNotifications());
    unawaited(_runRecurringCatchUp());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_runRecurringCatchUp());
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
      await ref.read(notificationsServiceProvider).init();
      debugPrint('NotificationsService: initialized');
    } on Object catch (e) {
      debugPrint('NotificationsService init failed: $e');
    }
  }

  /// Runs the recurring catch-up engine off the critical path.
  ///
  /// Errors are logged, never surfaced: a failing engine must not break
  /// app startup or resume. Afterwards the pending-confirmations provider
  /// is invalidated so any UI showing ask-first pendings picks up the new
  /// run's results.
  Future<void> _runRecurringCatchUp() async {
    try {
      final run = await ref.read(recurringEngineProvider).runCatchUp();
      debugPrint(
        'RecurringEngine: posted ${run.postedCount}, '
        '${run.pendingCount} pending confirmation(s)',
      );
      if (mounted) ref.invalidate(pendingRecurringConfirmationsProvider);
    } on Object catch (e) {
      debugPrint('RecurringEngine catch-up failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    return DynamicColorBuilder(
      builder: (lightDynamic, darkDynamic) {
        return MaterialApp.router(
          onGenerateTitle: (context) => AppLocalizations.of(context)!.appTitle,
          theme: AppTheme.light(lightDynamic),
          darkTheme: AppTheme.dark(darkDynamic),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        );
      },
    );
  }
}
