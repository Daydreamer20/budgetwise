import 'package:budgetwise/core/database/daos/settings_dao.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/seed/seed_service.dart';
import 'package:budgetwise/features/setup/data/setup_settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The app's [SettingsDao], from the shared database.
final Provider<SettingsDao> settingsDaoProvider = Provider<SettingsDao>(
  (ref) => ref.watch(appDatabaseProvider).settingsDao,
);

/// Typed access to the setup-related settings.
final Provider<SetupSettings> setupSettingsProvider = Provider<SetupSettings>(
  (ref) => SetupSettings(ref.watch(settingsDaoProvider)),
);

/// Whether the first-launch setup wizard has finished.
///
/// False while the flag is unset; drives the router's onboarding redirect.
final StreamProvider<bool> setupCompleteProvider = StreamProvider<bool>((ref) {
  return ref.watch(setupSettingsProvider).watchSetupComplete();
});

/// The default currency code chosen in the wizard (`'USD'` fallback).
final StreamProvider<String> defaultCurrencyProvider = StreamProvider<String>((
  ref,
) {
  return ref.watch(setupSettingsProvider).watchDefaultCurrency();
});

/// The month-start day (1–31) chosen in the wizard (`1` fallback).
///
/// Period math (dashboard current period, transaction list months) honors
/// this via the `monthStartDay` parameter of the period helpers.
final StreamProvider<int> monthStartDayProvider = StreamProvider<int>((ref) {
  return ref.watch(setupSettingsProvider).watchMonthStartDay();
});

/// The [SeedService] used by the wizard's category-pack step.
final Provider<SeedService> seedServiceProvider = Provider<SeedService>(
  (ref) => SeedService(ref.watch(appDatabaseProvider)),
);
