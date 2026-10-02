import 'package:budgetwise/core/money/number_format_override.dart';
import 'package:budgetwise/features/settings/data/app_settings.dart';
import 'package:budgetwise/features/setup/data/setup_providers.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Typed access to the general app preferences.
final Provider<AppSettings> appSettingsProvider = Provider<AppSettings>(
  (ref) => AppSettings(ref.watch(settingsDaoProvider)),
);

/// The theme mode (system default).
final StreamProvider<ThemeMode> themeModeProvider = StreamProvider<ThemeMode>((
  ref,
) {
  return ref.watch(appSettingsProvider).watchThemeMode();
});

/// Whether Material You dynamic colors are applied (default true).
final StreamProvider<bool> dynamicColorEnabledProvider = StreamProvider<bool>((
  ref,
) {
  return ref.watch(appSettingsProvider).watchDynamicColorEnabled();
});

/// The theme seed color.
final StreamProvider<Color> seedColorProvider = StreamProvider<Color>((ref) {
  return ref.watch(appSettingsProvider).watchSeedColor();
});

/// The user's profile name (empty when unset).
final StreamProvider<String> profileNameProvider = StreamProvider<String>((
  ref,
) {
  return ref.watch(appSettingsProvider).watchProfileName();
});

/// The locale override as a [Locale], or null to follow the system.
///
/// A stored tag that is not in [AppLocalizations.supportedLocales]
/// resolves to null, so a corrupt or stale value can never break
/// localization.
final StreamProvider<Locale?> localeOverrideProvider = StreamProvider<Locale?>((
  ref,
) {
  return ref
      .watch(appSettingsProvider)
      .watchLocaleOverride()
      .map(resolveLocaleOverride);
});

/// Resolves a stored locale-override tag against the supported locales.
///
/// Returns null for a null, empty, or unsupported tag.
Locale? resolveLocaleOverride(String? tag) {
  if (tag == null || tag.isEmpty) {
    return null;
  }
  for (final locale in AppLocalizations.supportedLocales) {
    if (locale.toLanguageTag() == tag) {
      return locale;
    }
  }
  return null;
}

/// The number-format override (follow-locale default).
final StreamProvider<NumberFormatOption> numberFormatOptionProvider =
    StreamProvider<NumberFormatOption>((ref) {
      return ref.watch(appSettingsProvider).watchNumberFormatOption();
    });

/// Whether charts use the color-blind-safe palette (default false).
final StreamProvider<bool> colorBlindSafeChartsProvider = StreamProvider<bool>((
  ref,
) {
  return ref.watch(appSettingsProvider).watchColorBlindSafeCharts();
});

/// Whether haptic feedback is enabled (default true).
final StreamProvider<bool> hapticsEnabledProvider = StreamProvider<bool>((ref) {
  return ref.watch(appSettingsProvider).watchHapticsEnabled();
});
