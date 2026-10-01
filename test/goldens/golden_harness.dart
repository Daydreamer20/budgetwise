import 'package:budgetwise/core/theme/app_theme.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

/// Font family name under which the pinned golden-test fonts are
/// registered. See [loadGoldenFonts].
const String goldenFontFamily = 'GoldenNoto';

/// Loads the pinned fonts for golden tests.
///
/// Golden tests must not depend on the fonts installed on the machine
/// running them: a developer laptop and CI Linux ship different system
/// fonts, which makes goldens flaky. The repo already bundles subset Noto
/// Sans TTFs for the report PDF export (`assets/fonts/`), so the goldens
/// reuse those instead of adding new binaries: they are small, they cover
/// the currency glyphs the app renders (₱ etc.), and they are identical
/// on every machine. Every golden test file calls this once in `setUpAll`.
Future<void> loadGoldenFonts() async {
  final loader = FontLoader(goldenFontFamily)
    ..addFont(rootBundle.load('assets/fonts/NotoSansReport-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/NotoSansReport-Bold.ttf'));
  await loader.load();
}

/// One golden configuration: a device size plus a brightness.
@immutable
class GoldenConfig {
  /// Creates a golden configuration.
  const new({required this.name, required this.size, required this.brightness});

  /// File-name suffix, e.g. `phone_light`.
  final String name;

  /// Logical surface size.
  final Size size;

  /// Light or dark theme.
  final Brightness brightness;
}

/// The golden matrix: phone + tablet, light + dark.
const List<GoldenConfig> goldenConfigs = [
  GoldenConfig(
    name: 'phone_light',
    size: Size(390, 844),
    brightness: Brightness.light,
  ),
  GoldenConfig(
    name: 'phone_dark',
    size: Size(390, 844),
    brightness: Brightness.dark,
  ),
  GoldenConfig(
    name: 'tablet_light',
    size: Size(820, 1180),
    brightness: Brightness.light,
  ),
  GoldenConfig(
    name: 'tablet_dark',
    size: Size(820, 1180),
    brightness: Brightness.dark,
  ),
];

/// Pumps [screen] for a golden capture.
///
/// * The surface is set to [config]'s size at 1.0 device-pixel ratio
///   (reset in tearDown) so captures are small and deterministic.
/// * The app theme for [config]'s brightness is applied with every text
///   style's font family replaced by the pinned [goldenFontFamily]; a
///   [DefaultTextStyle] additionally pins the family for text that does
///   not go through the theme (e.g. fl_chart labels).
/// * `pumpAndSettle` is awaited so chart and progress-bar animations
///   finish — animations are captured in their settled end state.
Future<void> pumpGolden(
  WidgetTester tester, {
  required Widget screen,
  required List<Override> overrides,
  required GoldenConfig config,
}) async {
  tester.view.physicalSize = config.size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final base = config.brightness == Brightness.light
      ? AppTheme.light()
      : AppTheme.dark();
  final theme = base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: goldenFontFamily),
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: theme,
        // The debug banner is deterministic but adds noise to every
        // capture and can mask AppBar regressions.
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: DefaultTextStyle(
          style: const TextStyle(fontFamily: goldenFontFamily),
          child: screen,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
