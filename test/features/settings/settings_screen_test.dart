import 'dart:io';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/security/data/database_key_store.dart';
import 'package:budgetwise/features/security/data/pin_store.dart';
import 'package:budgetwise/features/security/data/privacy_providers.dart';
import 'package:budgetwise/features/security/data/wipe_service.dart';
import 'package:budgetwise/features/settings/data/app_settings_providers.dart';
import 'package:budgetwise/features/settings/presentation/about_screen.dart';
import 'package:budgetwise/features/settings/presentation/appearance_screen.dart';
import 'package:budgetwise/features/settings/presentation/settings_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../core/database/test_database.dart';

/// A [WipeService] that records wipes instead of deleting anything.
class _FakeWipeService extends WipeService {
  new()
    : super(
        databaseFile: () async => File(''),
        attachmentsDirectory: () async => Directory(''),
        pinStore: InMemoryPinStore(),
        keyStore: InMemoryDatabaseKeyStore(),
        closeDatabase: () async {},
      );

  int wipeCount = 0;

  @override
  Future<void> wipeAll() async {
    wipeCount++;
  }
}

Future<({AppDatabase db, _FakeWipeService wipeService})> _pumpSettingsApp(
  WidgetTester tester,
) async {
  final db = openTestDatabase();
  final wipeService = _FakeWipeService();
  final router = GoRouter(
    initialLocation: '/settings',
    routes: [
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/settings/appearance',
        builder: (context, state) => const AppearanceScreen(),
      ),
      GoRoute(
        path: '/settings/about',
        builder: (context, state) => const AboutScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) =>
            const Scaffold(body: Text('onboarding-placeholder')),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        wipeServiceProvider.overrideWithValue(wipeService),
      ],
      child: MaterialApp.router(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (db: db, wipeService: wipeService);
}

Future<void> _closeDatabase(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

void main() {
  group('SettingsScreen', () {
    testWidgets('renders every section and row', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      final env = await _pumpSettingsApp(tester);
      try {
        expect(find.text('Settings'), findsOneWidget);
        for (final section in [
          'General',
          'Privacy & security',
          'Data',
          'Danger zone',
        ]) {
          await tester.scrollUntilVisible(find.text(section), 200);
          expect(find.text(section), findsOneWidget);
        }
        // 'Appearance' and 'About' are both a section header and a row.
        expect(find.text('Appearance'), findsNWidgets(2));
        expect(find.text('About'), findsNWidgets(2));
        // Back to the top: the section loop above scrolled the lazy list
        // to the bottom, unbuilding the rows the loop below asserts
        // top-down.
        await tester.drag(find.byType(ListView), const Offset(0, 5000));
        await tester.pumpAndSettle();
        for (final row in [
          'Profile name',
          'Language',
          'Number format',
          'Month start day',
          'Default currency',
          'Haptic feedback',
          'Privacy mode',
          'Notifications',
          'App lock & security',
          'Import CSV',
          'Backup & restore',
          'Explore demo data',
          'Erase all data',
        ]) {
          await tester.scrollUntilVisible(find.text(row), 200);
          expect(find.text(row), findsOneWidget);
        }
      } finally {
        await _closeDatabase(tester, env.db);
      }
    });

    testWidgets('profile name dialog saves and the row shows it', (
      tester,
    ) async {
      final env = await _pumpSettingsApp(tester);
      try {
        expect(find.text('Not set'), findsOneWidget);
        await tester.tap(find.byKey(const Key('settingsProfileRow')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('profileNameField')),
          'Hekki',
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('profileNameSave')));
        await tester.pumpAndSettle();
        expect(find.text('Hekki'), findsOneWidget);

        final container = ProviderScope.containerOf(
          tester.element(find.byType(SettingsScreen)),
        );
        expect(
          await container.read(appSettingsProvider).profileName(),
          'Hekki',
        );
      } finally {
        await _closeDatabase(tester, env.db);
      }
    });

    testWidgets('language dialog offers system and English', (tester) async {
      final env = await _pumpSettingsApp(tester);
      try {
        await tester.tap(find.byKey(const Key('settingsLanguageRow')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('languageOption-system')), findsOneWidget);
        expect(find.byKey(const Key('languageOption-en')), findsOneWidget);
        await tester.tap(find.byKey(const Key('languageOption-en')));
        await tester.pumpAndSettle();
        // The dialog pops on selection and the row shows the locale name.
        expect(find.byKey(const Key('languageOption-en')), findsNothing);
        expect(find.text('English'), findsOneWidget);
      } finally {
        await _closeDatabase(tester, env.db);
      }
    });

    testWidgets('number format dialog applies the european style', (
      tester,
    ) async {
      final env = await _pumpSettingsApp(tester);
      try {
        final row = find.byKey(const Key('settingsNumberFormatRow'));
        expect(
          find.descendant(of: row, matching: find.text('Follow system')),
          findsOneWidget,
        );
        await tester.tap(row);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('numberFormatOption-europeanStyle')),
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: row, matching: find.text('1.234,56')),
          findsOneWidget,
        );
      } finally {
        await _closeDatabase(tester, env.db);
      }
    });

    testWidgets('month start day stepper saves the new day', (tester) async {
      final env = await _pumpSettingsApp(tester);
      try {
        expect(find.text('Day 1'), findsOneWidget);
        await tester.tap(find.byKey(const Key('settingsMonthStartDayRow')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('settingsMonthDayPlus')));
        await tester.pump();
        expect(find.byKey(const Key('settingsMonthDayValue')), findsOneWidget);
        expect(
          tester
              .widget<Text>(find.byKey(const Key('settingsMonthDayValue')))
              .data,
          '2',
        );
        await tester.tap(find.byKey(const Key('settingsMonthDaySave')));
        await tester.pumpAndSettle();
        expect(find.text('Day 2'), findsOneWidget);
      } finally {
        await _closeDatabase(tester, env.db);
      }
    });

    testWidgets('currency picker searches and selects', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      final env = await _pumpSettingsApp(tester);
      try {
        await tester.tap(find.byKey(const Key('settingsCurrencyRow')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('currencyPickerSearch')),
          'euro',
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('currencyPicker-EUR')));
        await tester.pumpAndSettle();
        expect(find.text('EUR — Euro'), findsOneWidget);
      } finally {
        await _closeDatabase(tester, env.db);
      }
    });

    testWidgets('appearance row navigates to the appearance screen', (
      tester,
    ) async {
      final env = await _pumpSettingsApp(tester);
      try {
        await tester.tap(find.byKey(const Key('settingsAppearanceRow')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('themeModeSegmented')), findsOneWidget);
      } finally {
        await _closeDatabase(tester, env.db);
      }
    });

    testWidgets('about row navigates to the about screen', (tester) async {
      final env = await _pumpSettingsApp(tester);
      try {
        await tester.tap(find.widgetWithText(ListTile, 'About').last);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('aboutVersionRow')), findsOneWidget);
      } finally {
        await _closeDatabase(tester, env.db);
      }
    });

    testWidgets('privacy switch toggles privacy mode', (tester) async {
      final env = await _pumpSettingsApp(tester);
      try {
        final container = ProviderScope.containerOf(
          tester.element(find.byType(SettingsScreen)),
        );
        await tester.tap(find.byKey(const Key('settingsPrivacySwitch')));
        await tester.pumpAndSettle();
        expect(container.read(privacyModeProvider).value, isTrue);
        await tester.tap(find.byKey(const Key('settingsPrivacySwitch')));
        await tester.pumpAndSettle();
        expect(container.read(privacyModeProvider).value, isFalse);
      } finally {
        await _closeDatabase(tester, env.db);
      }
    });

    testWidgets('haptics switch toggles haptic feedback', (tester) async {
      final env = await _pumpSettingsApp(tester);
      try {
        final container = ProviderScope.containerOf(
          tester.element(find.byType(SettingsScreen)),
        );
        // Default on.
        expect(container.read(hapticsEnabledProvider).value, isTrue);
        await tester.tap(find.byKey(const Key('settingsHapticsSwitch')));
        await tester.pumpAndSettle();
        expect(container.read(hapticsEnabledProvider).value, isFalse);
        await tester.tap(find.byKey(const Key('settingsHapticsSwitch')));
        await tester.pumpAndSettle();
        expect(container.read(hapticsEnabledProvider).value, isTrue);
      } finally {
        await _closeDatabase(tester, env.db);
      }
    });

    testWidgets('erase flow double-confirms, wipes, and restarts', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      final env = await _pumpSettingsApp(tester);
      try {
        await tester.scrollUntilVisible(
          find.byKey(const Key('settingsEraseRow')),
          200,
        );
        // Scroll precisely into the tappable area: scrollUntilVisible can
        // leave the row straddling the viewport edge after layout shifts.
        await tester.ensureVisible(find.byKey(const Key('settingsEraseRow')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('settingsEraseRow')));
        await tester.pumpAndSettle();
        // First confirmation.
        expect(find.text('Erase all data?'), findsOneWidget);
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();
        // Second confirmation.
        expect(find.text('Are you absolutely sure?'), findsOneWidget);
        // Canceling the second dialog aborts the wipe.
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(env.wipeService.wipeCount, 0);

        // Reopen and confirm both dialogs.
        await tester.tap(find.byKey(const Key('settingsEraseRow')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Erase everything'));
        await tester.pumpAndSettle();
        expect(env.wipeService.wipeCount, 1);
        expect(find.text('onboarding-placeholder'), findsOneWidget);
      } finally {
        await _closeDatabase(tester, env.db);
      }
    });
  });
}
