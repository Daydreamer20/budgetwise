import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/theme/app_theme.dart';
import 'package:budgetwise/features/settings/data/app_settings.dart';
import 'package:budgetwise/features/settings/data/app_settings_providers.dart';
import 'package:budgetwise/features/settings/presentation/appearance_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

Future<AppDatabase> _pumpAppearance(WidgetTester tester) async {
  final db = openTestDatabase();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: AppearanceScreen(),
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
  group('AppearanceScreen', () {
    testWidgets('theme mode segmented control persists the choice', (
      tester,
    ) async {
      final db = await _pumpAppearance(tester);
      try {
        final container = ProviderScope.containerOf(
          tester.element(find.byType(AppearanceScreen)),
        );
        // System is selected by default.
        final segmented = tester.widget<SegmentedButton<ThemeMode>>(
          find.byKey(const Key('themeModeSegmented')),
        );
        expect(segmented.selected, {ThemeMode.system});

        await tester.tap(find.text('Dark'));
        await tester.pumpAndSettle();
        expect(
          await container.read(appSettingsProvider).themeMode(),
          ThemeMode.dark,
        );
        expect(
          tester
              .widget<SegmentedButton<ThemeMode>>(
                find.byKey(const Key('themeModeSegmented')),
              )
              .selected,
          {ThemeMode.dark},
        );

        await tester.tap(find.text('Light'));
        await tester.pumpAndSettle();
        expect(
          await container.read(appSettingsProvider).themeMode(),
          ThemeMode.light,
        );
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('dynamic color switch toggles the setting', (tester) async {
      final db = await _pumpAppearance(tester);
      try {
        final container = ProviderScope.containerOf(
          tester.element(find.byType(AppearanceScreen)),
        );
        final tile = tester.widget<SwitchListTile>(
          find.byKey(const Key('dynamicColorSwitch')),
        );
        expect(tile.value, isTrue);

        await tester.tap(find.byKey(const Key('dynamicColorSwitch')));
        await tester.pumpAndSettle();
        expect(
          await container.read(appSettingsProvider).isDynamicColorEnabled(),
          isFalse,
        );
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('color-blind-safe charts switch toggles the setting', (
      tester,
    ) async {
      final db = await _pumpAppearance(tester);
      try {
        final container = ProviderScope.containerOf(
          tester.element(find.byType(AppearanceScreen)),
        );
        final tile = tester.widget<SwitchListTile>(
          find.byKey(const Key('colorBlindChartsSwitch')),
        );
        expect(tile.value, isFalse);

        await tester.tap(find.byKey(const Key('colorBlindChartsSwitch')));
        await tester.pumpAndSettle();
        expect(
          await container.read(appSettingsProvider).isColorBlindSafeCharts(),
          isTrue,
        );
        expect(
          tester
              .widget<SwitchListTile>(
                find.byKey(const Key('colorBlindChartsSwitch')),
              )
              .value,
          isTrue,
        );
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('seed color swatch persists the pick', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      final db = await _pumpAppearance(tester);
      try {
        final container = ProviderScope.containerOf(
          tester.element(find.byType(AppearanceScreen)),
        );
        const blue = Color(0xFF1565C0);
        await tester.scrollUntilVisible(
          find.byKey(const Key('seedColor-ff1565c0')),
          200,
        );
        await tester.tap(find.byKey(const Key('seedColor-ff1565c0')));
        await tester.pumpAndSettle();
        expect(await container.read(appSettingsProvider).seedColor(), blue);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('current seed color renders selected', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      final db = openTestDatabase();
      try {
        await AppSettings(db.settingsDao).setSeedColor(const Color(0xFFC62828));
        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: const MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: AppearanceScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const Key('seedColor-ffc62828')),
          200,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('seedColor-ffc62828')),
            matching: find.byIcon(Icons.check),
          ),
          findsOneWidget,
        );
        // The default seed is no longer selected.
        expect(
          find.descendant(
            of: find.byKey(
              Key(
                'seedColor-'
                '${kSeedColor.toARGB32().toRadixString(16).padLeft(8, '0')}',
              ),
            ),
            matching: find.byIcon(Icons.check),
          ),
          findsNothing,
        );
      } finally {
        await _closeDatabase(tester, db);
      }
    });
  });
}
