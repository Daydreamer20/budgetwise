import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/settings/data/crash_reporting.dart';
import 'package:budgetwise/features/settings/data/crash_reporting_providers.dart';
import 'package:budgetwise/features/settings/presentation/crash_reports_screen.dart';
import 'package:budgetwise/features/settings/presentation/settings_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../core/database/test_database.dart';

CrashReport _report(String message, {DateTime? at}) => CrashReport(
  timestamp: at ?? DateTime.utc(2026, 10, 4, 12),
  errorType: 'StateError',
  message: message,
  stackTrace: 'frame1\nframe2',
  appVersion: '1.0.0 (1)',
  platform: 'linux',
);

/// A real service with test seams: in-memory store, no-op installer.
CrashReportingService _testService(InMemoryCrashReportStore store) {
  return CrashReportingService(
    store: store,
    installErrorHandlers: ({required onError}) {},
    loadAppVersion: () async => '1.0.0 (1)',
    clock: () => DateTime.utc(2026, 10, 4, 12),
  );
}

Future<AppDatabase> _pumpSettings(
  WidgetTester tester, {
  required InMemoryCrashReportStore store,
  required CrashReportingService service,
}) async {
  final db = openTestDatabase();
  final router = GoRouter(
    initialLocation: '/settings',
    routes: [
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/settings/crash-reports',
        builder: (context, state) => const CrashReportsScreen(),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        crashReportStoreProvider.overrideWithValue(store),
        crashReportingServiceProvider.overrideWithValue(service),
      ],
      child: MaterialApp.router(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return db;
}

Future<void> _closeDatabase(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

void main() {
  group('crash-reporting settings toggle', () {
    testWidgets('toggle persists the flag and starts/stops the service', (
      tester,
    ) async {
      final store = InMemoryCrashReportStore();
      final service = _testService(store);
      final db = await _pumpSettings(tester, store: store, service: service);
      try {
        final settings = CrashReportingSettings(db.settingsDao);
        expect(await settings.isEnabled(), isFalse);
        expect(service.isRunning, isFalse);

        final toggle = find.byKey(const Key('settingsCrashReportingSwitch'));
        await tester.scrollUntilVisible(toggle, 200);
        await tester.pumpAndSettle();
        await tester.tap(toggle);
        await tester.pumpAndSettle();

        expect(await settings.isEnabled(), isTrue);
        expect(service.isRunning, isTrue);

        await tester.tap(toggle);
        await tester.pumpAndSettle();

        expect(await settings.isEnabled(), isFalse);
        expect(service.isRunning, isFalse);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('disabling wipes previously recorded reports', (tester) async {
      final store = InMemoryCrashReportStore([_report('boom')]);
      final service = _testService(store);
      final db = await _pumpSettings(tester, store: store, service: service);
      try {
        // Enable, then disable: revoking consent deletes the journal.
        final toggle = find.byKey(const Key('settingsCrashReportingSwitch'));
        await tester.scrollUntilVisible(toggle, 200);
        await tester.pumpAndSettle();
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(store.length, equals(1));
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(store.length, equals(0));
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('privacy note is always visible under the toggle', (
      tester,
    ) async {
      final store = InMemoryCrashReportStore();
      final db = await _pumpSettings(
        tester,
        store: store,
        service: _testService(store),
      );
      try {
        final l10n = AppLocalizations.of(
          tester.element(find.byType(SettingsScreen)),
        )!;
        final toggle = find.byKey(const Key('settingsCrashReportingSwitch'));
        await tester.scrollUntilVisible(toggle, 200);
        await tester.pumpAndSettle();
        expect(
          find.text(l10n.settingsCrashReportingPrivacyNote),
          findsOneWidget,
        );
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('crash reports row opens the reports screen', (tester) async {
      final store = InMemoryCrashReportStore();
      final db = await _pumpSettings(
        tester,
        store: store,
        service: _testService(store),
      );
      try {
        final row = find.byKey(const Key('settingsCrashReportsRow'));
        await tester.scrollUntilVisible(row, 200);
        await tester.pumpAndSettle();
        await tester.tap(row);
        await tester.pumpAndSettle();
        expect(find.byType(CrashReportsScreen), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });
  });

  group('crash reports screen', () {
    testWidgets('lists reports newest-first with error summaries', (
      tester,
    ) async {
      final store = InMemoryCrashReportStore([
        _report('first', at: DateTime.utc(2026, 10, 3, 8)),
        _report('second', at: DateTime.utc(2026, 10, 4, 9)),
      ]);
      final db = openTestDatabase();
      final router = GoRouter(
        initialLocation: '/settings/crash-reports',
        routes: [
          GoRoute(
            path: '/settings/crash-reports',
            builder: (context, state) => const CrashReportsScreen(),
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            crashReportStoreProvider.overrideWithValue(store),
          ],
          child: MaterialApp.router(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      try {
        // Newest first.
        final tiles = tester.widgetList<CrashReportTile>(
          find.byType(CrashReportTile),
        );
        expect(tiles.map((t) => t.report.message), equals(['second', 'first']));
        expect(find.textContaining('StateError'), findsNWidgets(2));
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('empty store shows the empty state', (tester) async {
      final db = openTestDatabase();
      final router = GoRouter(
        initialLocation: '/settings/crash-reports',
        routes: [
          GoRoute(
            path: '/settings/crash-reports',
            builder: (context, state) => const CrashReportsScreen(),
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            crashReportStoreProvider.overrideWithValue(
              InMemoryCrashReportStore(),
            ),
          ],
          child: MaterialApp.router(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      try {
        final l10n = AppLocalizations.of(
          tester.element(find.byType(CrashReportsScreen)),
        )!;
        expect(find.text(l10n.crashReportsEmptyTitle), findsOneWidget);
        expect(find.byKey(const Key('crashReportsClearButton')), findsNothing);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('clear asks for confirmation and wipes the journal', (
      tester,
    ) async {
      final store = InMemoryCrashReportStore([_report('boom')]);
      final db = openTestDatabase();
      final router = GoRouter(
        initialLocation: '/settings/crash-reports',
        routes: [
          GoRoute(
            path: '/settings/crash-reports',
            builder: (context, state) => const CrashReportsScreen(),
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            crashReportStoreProvider.overrideWithValue(store),
          ],
          child: MaterialApp.router(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      try {
        final l10n = AppLocalizations.of(
          tester.element(find.byType(CrashReportsScreen)),
        )!;
        await tester.tap(find.byKey(const Key('crashReportsClearButton')));
        await tester.pumpAndSettle();
        expect(find.text(l10n.crashReportsClearTitle), findsOneWidget);
        await tester.tap(
          find.byKey(const Key('crashReportsClearConfirmButton')),
        );
        await tester.pumpAndSettle();
        expect(store.length, equals(0));
        expect(find.text(l10n.crashReportsCleared), findsOneWidget);
        expect(find.text(l10n.crashReportsEmptyTitle), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('expanding a report shows the stack trace', (tester) async {
      final store = InMemoryCrashReportStore([_report('boom')]);
      final db = openTestDatabase();
      final router = GoRouter(
        initialLocation: '/settings/crash-reports',
        routes: [
          GoRoute(
            path: '/settings/crash-reports',
            builder: (context, state) => const CrashReportsScreen(),
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            crashReportStoreProvider.overrideWithValue(store),
          ],
          child: MaterialApp.router(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      try {
        final l10n = AppLocalizations.of(
          tester.element(find.byType(CrashReportsScreen)),
        )!;
        await tester.tap(find.byType(ExpansionTile).first);
        await tester.pumpAndSettle();
        expect(find.text(l10n.crashReportsDetails), findsOneWidget);
        expect(find.text('frame1\nframe2'), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });
  });
}
