import 'dart:async';

import 'package:budgetwise/core/haptics/haptics_providers.dart';
import 'package:budgetwise/features/accounts/presentation/accounts_screen.dart';
import 'package:budgetwise/features/accounts/presentation/archived_accounts_screen.dart';
import 'package:budgetwise/features/ai/presentation/remote_chat_screen.dart';
import 'package:budgetwise/features/backup/presentation/backup_screen.dart';
import 'package:budgetwise/features/budgets/budgets_screen.dart';
import 'package:budgetwise/features/budgets/presentation/archived_budgets_screen.dart';
import 'package:budgetwise/features/budgets/presentation/budget_detail_screen.dart';
import 'package:budgetwise/features/budgets/presentation/budget_report_screen.dart';
import 'package:budgetwise/features/calendar/presentation/calendar_screen.dart';
import 'package:budgetwise/features/dashboard/dashboard_screen.dart';
import 'package:budgetwise/features/debts/presentation/debt_detail_screen.dart';
import 'package:budgetwise/features/debts/presentation/debts_screen.dart';
import 'package:budgetwise/features/goals/presentation/archived_goals_screen.dart';
import 'package:budgetwise/features/goals/presentation/goal_detail_screen.dart';
import 'package:budgetwise/features/goals/presentation/goals_screen.dart';
import 'package:budgetwise/features/import_export/presentation/import_wizard_screen.dart';
import 'package:budgetwise/features/notifications/presentation/notifications_settings_screen.dart';
import 'package:budgetwise/features/recurring/presentation/subscriptions_screen.dart';
import 'package:budgetwise/features/recurring/presentation/upcoming_bills_screen.dart';
import 'package:budgetwise/features/reports/reports_screen.dart';
import 'package:budgetwise/features/security/data/app_lock.dart';
import 'package:budgetwise/features/security/presentation/lock_screen.dart';
import 'package:budgetwise/features/security/presentation/security_settings_screen.dart';
import 'package:budgetwise/features/settings/presentation/about_screen.dart';
import 'package:budgetwise/features/settings/presentation/appearance_screen.dart';
import 'package:budgetwise/features/settings/presentation/crash_reports_screen.dart';
import 'package:budgetwise/features/settings/presentation/settings_screen.dart';
import 'package:budgetwise/features/setup/data/setup_providers.dart';
import 'package:budgetwise/features/setup/presentation/setup_wizard_screen.dart';
import 'package:budgetwise/features/transactions/presentation/quick_add_sheet.dart';
import 'package:budgetwise/features/transactions/transactions_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Notifies the router when the setup-complete status or the lock state
/// changes so the redirect re-evaluates — e.g. right after the wizard
/// finishes and the user must land on the dashboard, or right after an
/// unlock when the user must land where they were headed.
class _RouterRefresh extends ChangeNotifier {
  new(Ref ref) {
    _setupSubscription = ref.listen<AsyncValue<bool>>(
      setupCompleteProvider,
      (_, _) => notifyListeners(),
    );
    _lockSubscription = ref.listen<AppLockState>(
      appLockProvider,
      (_, _) => notifyListeners(),
    );
  }

  late final ProviderSubscription<AsyncValue<bool>> _setupSubscription;
  late final ProviderSubscription<AppLockState> _lockSubscription;

  @override
  void dispose() {
    _setupSubscription.close();
    _lockSubscription.close();
    super.dispose();
  }
}

/// The app's [GoRouter], exposed via Riverpod.
///
/// Shell: 4 bottom-nav branches (Dashboard, Transactions, Budgets, Reports)
/// plus a center ＋ destination that opens the quick-add sheet modally.
/// The redirect hook gates on the persisted setup flag (first-launch
/// wizard) and the app lock.
final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefresh(ref);
  ref.onDispose(refresh.dispose);
  return GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final container = ProviderScope.containerOf(context);
      final setupStatus = container.read(setupCompleteProvider);
      // Read the lock state machine directly (not via appLockedProvider):
      // the redirect runs synchronously inside the router's refresh
      // notification, and a computed dependent may still hold its cached
      // value at that point.
      final locked = container.read(appLockProvider).locked;
      final location = state.matchedLocation;

      String? lockRedirect() {
        if (locked && location != '/lock') {
          // Remember where the user was headed so a successful unlock can
          // return there. Every route funnels through /lock while locked,
          // so deep links cannot bypass the gate. The write is deferred
          // past the build: the redirect runs inside the widget build,
          // where modifying a provider is not allowed.
          final pendingLocation = location;
          unawaited(
            Future.microtask(
              () => container.read(postUnlockLocationProvider.notifier).state =
                  pendingLocation,
            ),
          );
          return '/lock';
        }
        if (!locked && location == '/lock') {
          return '/';
        }
        return null;
      }

      final onboardingComplete = setupStatus.value;
      if (onboardingComplete == null) {
        // The setup flag is still loading; the refresh listenable re-runs
        // this once the database answers. Meanwhile the lock gate applies
        // so content is never shown before the lock state is known.
        return lockRedirect();
      }
      if (!onboardingComplete) {
        // The setup wizard takes precedence over the lock: a fresh install
        // has no PIN yet, so there is nothing to lock.
        return location == '/onboarding' ? null : '/onboarding';
      }
      if (location == '/onboarding') {
        return '/';
      }
      return lockRedirect();
    },
    routes: [
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const SetupWizardScreen(),
      ),
      GoRoute(path: '/lock', builder: (context, state) => const LockScreen()),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
        routes: [
          GoRoute(
            path: 'notifications',
            builder: (context, state) => const NotificationsSettingsScreen(),
          ),
          GoRoute(
            path: 'security',
            builder: (context, state) => const SecuritySettingsScreen(),
          ),
          GoRoute(
            path: 'crash-reports',
            builder: (context, state) => const CrashReportsScreen(),
          ),
          GoRoute(
            path: 'appearance',
            builder: (context, state) => const AppearanceScreen(),
          ),
          GoRoute(
            path: 'about',
            builder: (context, state) => const AboutScreen(),
            routes: [
              GoRoute(
                path: 'privacy',
                builder: (context, state) => const PrivacyPolicyScreen(),
              ),
            ],
          ),
          GoRoute(
            path: 'import',
            builder: (context, state) => const ImportWizardScreen(),
          ),
          GoRoute(
            path: 'backup',
            builder: (context, state) => const BackupScreen(),
          ),
          GoRoute(
            path: 'chat',
            builder: (context, state) => const RemoteChatScreen(),
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            ScaffoldWithNavBar(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) => const DashboardScreen(),
                routes: [
                  GoRoute(
                    path: 'accounts',
                    builder: (context, state) => const AccountsScreen(),
                    routes: [
                      GoRoute(
                        path: 'archived',
                        builder: (context, state) =>
                            const ArchivedAccountsScreen(),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'bills',
                    builder: (context, state) => const UpcomingBillsScreen(),
                  ),
                  GoRoute(
                    path: 'subscriptions',
                    builder: (context, state) => const SubscriptionsScreen(),
                  ),
                  GoRoute(
                    path: 'debts',
                    builder: (context, state) => const DebtsScreen(),
                    routes: [
                      GoRoute(
                        path: ':debtId',
                        builder: (context, state) => DebtDetailScreen(
                          debtId: state.pathParameters['debtId']!,
                        ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'goals',
                    builder: (context, state) => const GoalsScreen(),
                    routes: [
                      GoRoute(
                        path: 'archived',
                        builder: (context, state) =>
                            const ArchivedGoalsScreen(),
                      ),
                      GoRoute(
                        path: ':goalId',
                        builder: (context, state) => GoalDetailScreen(
                          goalId: state.pathParameters['goalId']!,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/transactions',
                builder: (context, state) => const TransactionsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/budgets',
                builder: (context, state) => const BudgetsScreen(),
                routes: [
                  GoRoute(
                    path: 'archived',
                    builder: (context, state) => const ArchivedBudgetsScreen(),
                  ),
                  GoRoute(
                    path: ':budgetId',
                    builder: (context, state) => BudgetDetailScreen(
                      budgetId: state.pathParameters['budgetId']!,
                    ),
                    routes: [
                      GoRoute(
                        path: 'report',
                        builder: (context, state) => BudgetReportScreen(
                          budgetId: state.pathParameters['budgetId']!,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/reports',
                builder: (context, state) => const ReportsScreen(),
                routes: [
                  GoRoute(
                    path: 'calendar',
                    builder: (context, state) => const CalendarScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

/// Bottom-navigation shell around the tab branches.
///
/// Five destinations: Dashboard · Transactions · ＋ · Budgets · Reports.
/// The center ＋ has no branch — tapping it opens [QuickAddSheet] modally
/// instead of navigating.
class ScaffoldWithNavBar extends ConsumerWidget {
  /// Creates the shell around [navigationShell].
  const new({required this.navigationShell, super.key});

  /// The shell whose branch is displayed in the body.
  final StatefulNavigationShell navigationShell;

  /// Maps a bottom-nav destination index to a shell branch index.
  ///
  /// Destination 2 is the center ＋ (no branch); destinations after it
  /// shift down by one.
  static int branchForDestination(int destination) =>
      destination < 2 ? destination : destination - 1;

  /// Maps a shell branch index back to a bottom-nav destination index.
  static int destinationForBranch(int branch) =>
      branch < 2 ? branch : branch + 1;

  void _onDestinationSelected(
    BuildContext context,
    WidgetRef ref,
    int destination,
  ) {
    unawaited(ref.read(appHapticsProvider).selection());
    if (destination == 2) {
      unawaited(
        showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => const QuickAddSheet(),
        ),
      );
      return;
    }
    navigationShell.goBranch(branchForDestination(destination));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: destinationForBranch(navigationShell.currentIndex),
        onDestinationSelected: (destination) =>
            _onDestinationSelected(context, ref, destination),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.dashboard_outlined),
            selectedIcon: const Icon(Icons.dashboard),
            label: l10n.navDashboard,
          ),
          NavigationDestination(
            icon: const Icon(Icons.receipt_long_outlined),
            selectedIcon: const Icon(Icons.receipt_long),
            label: l10n.navTransactions,
          ),
          NavigationDestination(
            icon: const Icon(Icons.add_circle_outline),
            selectedIcon: const Icon(Icons.add_circle),
            label: l10n.navAdd,
          ),
          NavigationDestination(
            icon: const Icon(Icons.pie_chart_outline),
            selectedIcon: const Icon(Icons.pie_chart),
            label: l10n.navBudgets,
          ),
          NavigationDestination(
            icon: const Icon(Icons.bar_chart_outlined),
            selectedIcon: const Icon(Icons.bar_chart),
            label: l10n.navReports,
          ),
        ],
      ),
    );
  }
}
