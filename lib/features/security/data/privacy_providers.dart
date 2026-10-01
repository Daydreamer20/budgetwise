import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/widgets/money_text.dart';
import 'package:budgetwise/features/security/data/privacy_settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Typed access to the privacy-mode setting.
final Provider<PrivacySettings> privacySettingsProvider =
    Provider<PrivacySettings>(
      (ref) => PrivacySettings(ref.watch(appDatabaseProvider).settingsDao),
    );

/// Whether privacy mode is on: every [MoneyText] in the app renders the
/// masked placeholder instead of the amount.
///
/// False while the setting row is missing (fresh installs, corrupt
/// values), so the app is never stuck in a masked state it didn't ask
/// for.
final StreamProvider<bool> privacyModeProvider = StreamProvider<bool>((ref) {
  return ref.watch(privacySettingsProvider).watchPrivacyMode();
});
