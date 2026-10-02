import 'dart:async';

import 'package:budgetwise/core/theme/app_theme.dart';
import 'package:budgetwise/features/settings/data/app_settings.dart';
import 'package:budgetwise/features/settings/data/app_settings_providers.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Localized label for a [ThemeMode] option.
///
/// Shared with the settings home, which shows the current mode as the
/// appearance row's subtitle.
String themeModeLabel(AppLocalizations l10n, ThemeMode mode) => switch (mode) {
  ThemeMode.system => l10n.settingsThemeModeSystem,
  ThemeMode.light => l10n.settingsThemeModeLight,
  ThemeMode.dark => l10n.settingsThemeModeDark,
};

/// Preset seed colors for the theme color picker (A4).
///
/// The first entry is the app default ([kSeedColor]); the rest are
/// Material tonal seeds that produce accessible light/dark schemes.
const List<Color> seedColorPresets = <Color>[
  Color(0xFF0B6E4F),
  Color(0xFF1565C0),
  Color(0xFF3949AB),
  Color(0xFF6A1B9A),
  Color(0xFFC2185B),
  Color(0xFFC62828),
  Color(0xFFEF6C00),
  Color(0xFFF9A825),
  Color(0xFF2E7D32),
  Color(0xFF00838F),
  Color(0xFF5D4037),
  Color(0xFF455A64),
];

/// Appearance settings at `/settings/appearance` (PLAN.md A4).
///
/// Theme mode (system / light / dark), the Material You dynamic-color
/// toggle, and the seed-color picker. All state flows through Riverpod
/// providers backed by the Settings table; no direct database access.
class AppearanceScreen extends ConsumerWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final themeMode = ref.watch(themeModeProvider).value ?? ThemeMode.system;
    final dynamicColorEnabled =
        ref.watch(dynamicColorEnabledProvider).value ?? true;
    final seedColor = ref.watch(seedColorProvider).value ?? kSeedColor;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsAppearanceTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            l10n.settingsThemeModeTitle,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          SegmentedButton<ThemeMode>(
            key: const Key('themeModeSegmented'),
            segments: [
              for (final mode in ThemeMode.values)
                ButtonSegment<ThemeMode>(
                  value: mode,
                  label: Text(themeModeLabel(l10n, mode)),
                  icon: Icon(switch (mode) {
                    ThemeMode.system => Icons.settings_suggest_outlined,
                    ThemeMode.light => Icons.light_mode_outlined,
                    ThemeMode.dark => Icons.dark_mode_outlined,
                  }),
                ),
            ],
            selected: {themeMode},
            onSelectionChanged: (selected) {
              unawaited(
                ref.read(appSettingsProvider).setThemeMode(selected.single),
              );
            },
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            key: const Key('dynamicColorSwitch'),
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.settingsDynamicColorTitle),
            subtitle: Text(l10n.settingsDynamicColorSubtitle),
            value: dynamicColorEnabled,
            onChanged: (value) => unawaited(
              ref
                  .read(appSettingsProvider)
                  .setDynamicColorEnabled(enabled: value),
            ),
          ),
          const Divider(),
          const _ColorBlindChartsSwitch(),
          const Divider(),
          Text(
            l10n.settingsSeedColorTitle,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            l10n.settingsSeedColorSubtitle,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final (index, preset) in seedColorPresets.indexed)
                _SeedSwatch(
                  index: index,
                  color: preset,
                  selected: preset.toARGB32() == seedColor.toARGB32(),
                  onTap: () => unawaited(
                    ref.read(appSettingsProvider).setSeedColor(preset),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Toggle for the color-blind-safe chart palette (PLAN.md P3).
///
/// When on, the fl_chart palettes (donut slices, income/expense bars,
/// line colors) switch from the theme-derived colors to the Okabe-Ito
/// palette, which is designed for color vision deficiency. The setting
/// lives in the Settings table via [AppSettings]; charts read it through
/// [colorBlindSafeChartsProvider].
class _ColorBlindChartsSwitch extends ConsumerWidget {
  /// Creates the toggle row.
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final colorBlindSafe =
        ref.watch(colorBlindSafeChartsProvider).value ?? false;
    return SwitchListTile(
      key: const Key('colorBlindChartsSwitch'),
      contentPadding: EdgeInsets.zero,
      title: Text(l10n.settingsColorBlindChartsTitle),
      subtitle: Text(l10n.settingsColorBlindChartsSubtitle),
      value: colorBlindSafe,
      onChanged: (value) => unawaited(
        ref.read(appSettingsProvider).setColorBlindSafeCharts(enabled: value),
      ),
    );
  }
}

/// A 48dp seed-color swatch with a check mark when selected.
class _SeedSwatch extends StatelessWidget {
  const new({
    required this.index,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  /// 0-based position in [seedColorPresets] (the label is 1-based).
  final int index;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final checkColor =
        ThemeData.estimateBrightnessForColor(color) == Brightness.dark
        ? Colors.white
        : Colors.black;
    // The swatch has no text child, so the tooltip doubles as the
    // screen-reader label for this tap target.
    final label = AppLocalizations.of(context)!
        .settingsSeedColorOption(index + 1);
    return Tooltip(
      message: label,
      child: InkWell(
        key: Key(
          'seedColor-${color.toARGB32().toRadixString(16).padLeft(8, '0')}',
        ),
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: selected
                ? Border.all(
                    color: Theme.of(context).colorScheme.primary,
                    width: 3,
                  )
                : null,
          ),
          child: selected ? Icon(Icons.check, color: checkColor) : null,
        ),
      ),
    );
  }
}
